;; InvoiceX Market Smart Contract
;; A decentralized marketplace for trading unpaid SME invoices

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_INVOICE_NOT_FOUND (err u101))
(define-constant ERR_INVOICE_NOT_AVAILABLE (err u102))
(define-constant ERR_INSUFFICIENT_FUNDS (err u103))
(define-constant ERR_INVALID_AMOUNT (err u104))
(define-constant ERR_INVOICE_EXPIRED (err u105))
(define-constant ERR_ALREADY_PAID (err u106))
(define-constant ERR_NOT_OWNER (err u107))
(define-constant ERR_INVALID_DEBTOR (err u108))
(define-constant ERR_DISPUTE_EXISTS (err u109))
(define-constant ERR_NO_PAYMENT_DUE (err u110))
(define-constant ERR_INVALID_REPUTATION (err u111))

;; Invoice status constants
(define-constant STATUS_AVAILABLE u1)
(define-constant STATUS_SOLD u2)
(define-constant STATUS_PAID u3)
(define-constant STATUS_DISPUTED u4)
(define-constant STATUS_EXPIRED u5)

;; Data Variables
(define-data-var next-invoice-id uint u1)
(define-data-var platform-fee-rate uint u250) ;; 2.5% in basis points
(define-data-var dispute-timeout-blocks uint u1008) ;; ~1 week in blocks

;; Data Maps

;; Invoice data structure
(define-map invoices uint {
    issuer: principal,
    debtor: principal,
    amount: uint,
    discount-price: uint,
    due-date: uint,
    created-at: uint,
    status: uint,
    current-owner: principal,
    description: (string-ascii 256)
})

;; User reputation tracking
(define-map user-reputation principal {
    score: int,
    invoices-created: uint,
    invoices-paid-on-time: uint,
    invoices-disputed: uint,
    total-volume: uint
})

;; Invoice payments tracking
(define-map invoice-payments uint {
    paid-amount: uint,
    paid-at: uint,
    paid-by: principal
})

;; Dispute tracking
(define-map disputes uint {
    initiated-by: principal,
    initiated-at: uint,
    reason: (string-ascii 512),
    resolved: bool,
    resolution: (string-ascii 512)
})

;; Platform stats
(define-map platform-stats (string-ascii 32) uint)

;; Private Functions

;; Calculate platform fee
(define-private (calculate-platform-fee (amount uint))
    (/ (* amount (var-get platform-fee-rate)) u10000)
)

;; Check if invoice is expired
(define-private (is-invoice-expired (due-date uint))
    (> burn-block-height due-date)
)

;; Update user reputation
(define-private (update-user-stats (user principal) (volume uint) (on-time bool) (disputed bool))
    (let (
        (current-rep (default-to 
            { score: 0, invoices-created: u0, invoices-paid-on-time: u0, invoices-disputed: u0, total-volume: u0 }
            (map-get? user-reputation user)
        ))
    )
        (map-set user-reputation user {
            score: (+ (get score current-rep) (if on-time 10 (if disputed -20 0))),
            invoices-created: (+ (get invoices-created current-rep) u1),
            invoices-paid-on-time: (if on-time (+ (get invoices-paid-on-time current-rep) u1) (get invoices-paid-on-time current-rep)),
            invoices-disputed: (if disputed (+ (get invoices-disputed current-rep) u1) (get invoices-disputed current-rep)),
            total-volume: (+ (get total-volume current-rep) volume)
        })
    )
)

;; Validate invoice creation parameters
(define-private (validate-invoice-params (debtor principal) (amount uint) (discount-price uint) (due-date uint))
    (and
        (> amount u0)
        (> discount-price u0)
        (<= discount-price amount)
        (> due-date burn-block-height)
        (not (is-eq debtor tx-sender))
    )
)

;; Public Functions

;; Create a new invoice
(define-public (create-invoice (debtor principal) (amount uint) (discount-price uint) (due-date uint) (description (string-ascii 256)))
    (let (
        (invoice-id (var-get next-invoice-id))
        (platform-fee (calculate-platform-fee discount-price))
    )
        (asserts! (validate-invoice-params debtor amount discount-price due-date) ERR_INVALID_AMOUNT)
        (asserts! (> (len description) u0) ERR_INVALID_AMOUNT)
        
        ;; Create the invoice
        (map-set invoices invoice-id {
            issuer: tx-sender,
            debtor: debtor,
            amount: amount,
            discount-price: discount-price,
            due-date: due-date,
            created-at: burn-block-height,
            status: STATUS_AVAILABLE,
            current-owner: tx-sender,
            description: description
        })
        
        ;; Update user reputation
        (update-user-stats tx-sender amount false false)
        
        ;; Update platform stats
        (map-set platform-stats "total-invoices" 
            (+ (default-to u0 (map-get? platform-stats "total-invoices")) u1)
        )
        
        ;; Increment invoice ID for next invoice
        (var-set next-invoice-id (+ invoice-id u1))
        
        (ok invoice-id)
    )
)

;; Buy an available invoice
(define-public (buy-invoice (invoice-id uint))
    (let (
        (invoice (unwrap! (map-get? invoices invoice-id) ERR_INVOICE_NOT_FOUND))
        (discount-price (get discount-price invoice))
        (platform-fee (calculate-platform-fee discount-price))
        (seller-amount (- discount-price platform-fee))
    )
        (asserts! (is-eq (get status invoice) STATUS_AVAILABLE) ERR_INVOICE_NOT_AVAILABLE)
        (asserts! (not (is-invoice-expired (get due-date invoice))) ERR_INVOICE_EXPIRED)
        (asserts! (not (is-eq tx-sender (get current-owner invoice))) ERR_NOT_AUTHORIZED)
        
        ;; Transfer payment to seller
        (try! (stx-transfer? seller-amount tx-sender (get current-owner invoice)))
        
        ;; Transfer platform fee to contract owner
        (try! (stx-transfer? platform-fee tx-sender CONTRACT_OWNER))
        
        ;; Update invoice ownership and status
        (map-set invoices invoice-id (merge invoice {
            status: STATUS_SOLD,
            current-owner: tx-sender
        }))
        
        ;; Update platform stats
        (map-set platform-stats "total-volume" 
            (+ (default-to u0 (map-get? platform-stats "total-volume")) discount-price)
        )
        
        (ok true)
    )
)

;; Pay an invoice (called by debtor)
(define-public (pay-invoice (invoice-id uint))
    (let (
        (invoice (unwrap! (map-get? invoices invoice-id) ERR_INVOICE_NOT_FOUND))
        (amount (get amount invoice))
        (current-owner (get current-owner invoice))
        (issuer (get issuer invoice))
    )
        (asserts! (is-eq tx-sender (get debtor invoice)) ERR_NOT_AUTHORIZED)
        (asserts! (or (is-eq (get status invoice) STATUS_AVAILABLE) (is-eq (get status invoice) STATUS_SOLD)) ERR_ALREADY_PAID)
        
        ;; Transfer full amount to current owner
        (try! (stx-transfer? amount tx-sender current-owner))
        
        ;; Record payment
        (map-set invoice-payments invoice-id {
            paid-amount: amount,
            paid-at: burn-block-height,
            paid-by: tx-sender
        })
        
        ;; Update invoice status
        (map-set invoices invoice-id (merge invoice {
            status: STATUS_PAID
        }))
        
        ;; Update issuer reputation for on-time payment
        (update-user-stats issuer amount (not (is-invoice-expired (get due-date invoice))) false)
        
        ;; Update platform stats
        (map-set platform-stats "invoices-paid" 
            (+ (default-to u0 (map-get? platform-stats "invoices-paid")) u1)
        )
        
        (ok true)
    )
)

;; Initiate dispute for an invoice
(define-public (dispute-invoice (invoice-id uint) (reason (string-ascii 512)))
    (let (
        (invoice (unwrap! (map-get? invoices invoice-id) ERR_INVOICE_NOT_FOUND))
    )
        (asserts! (or (is-eq tx-sender (get current-owner invoice)) (is-eq tx-sender (get debtor invoice))) ERR_NOT_AUTHORIZED)
        (asserts! (not (is-eq (get status invoice) STATUS_PAID)) ERR_ALREADY_PAID)
        (asserts! (is-none (map-get? disputes invoice-id)) ERR_DISPUTE_EXISTS)
        (asserts! (> (len reason) u0) ERR_INVALID_AMOUNT)
        
        ;; Create dispute
        (map-set disputes invoice-id {
            initiated-by: tx-sender,
            initiated-at: burn-block-height,
            reason: reason,
            resolved: false,
            resolution: ""
        })
        
        ;; Update invoice status
        (map-set invoices invoice-id (merge invoice {
            status: STATUS_DISPUTED
        }))
        
        ;; Update issuer reputation for dispute
        (update-user-stats (get issuer invoice) (get amount invoice) false true)
        
        (ok true)
    )
)

;; Resolve dispute (admin function)
(define-public (resolve-dispute (invoice-id uint) (resolution (string-ascii 512)) (refund-buyer bool))
    (let (
        (invoice (unwrap! (map-get? invoices invoice-id) ERR_INVOICE_NOT_FOUND))
        (dispute (unwrap! (map-get? disputes invoice-id) ERR_INVOICE_NOT_FOUND))
    )
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
        (asserts! (not (get resolved dispute)) ERR_NOT_AUTHORIZED)
        
        ;; If refunding buyer, transfer discount price back
        (if refund-buyer
            (try! (stx-transfer? (get discount-price invoice) CONTRACT_OWNER (get current-owner invoice)))
            true
        )
        
        ;; Update dispute as resolved
        (map-set disputes invoice-id (merge dispute {
            resolved: true,
            resolution: resolution
        }))
        
        ;; Update invoice status
        (map-set invoices invoice-id (merge invoice {
            status: (if refund-buyer STATUS_AVAILABLE STATUS_EXPIRED)
        }))
        
        (ok true)
    )
)

;; Cancel invoice (only by issuer if not sold)
(define-public (cancel-invoice (invoice-id uint))
    (let (
        (invoice (unwrap! (map-get? invoices invoice-id) ERR_INVOICE_NOT_FOUND))
    )
        (asserts! (is-eq tx-sender (get issuer invoice)) ERR_NOT_AUTHORIZED)
        (asserts! (is-eq (get status invoice) STATUS_AVAILABLE) ERR_INVOICE_NOT_AVAILABLE)
        
        ;; Update invoice status to expired
        (map-set invoices invoice-id (merge invoice {
            status: STATUS_EXPIRED
        }))
        
        (ok true)
    )
)

;; Read-only functions

;; Get invoice details
(define-read-only (get-invoice (invoice-id uint))
    (map-get? invoices invoice-id)
)

;; Get user reputation
(define-read-only (get-user-reputation (user principal))
    (default-to 
        { score: 0, invoices-created: u0, invoices-paid-on-time: u0, invoices-disputed: u0, total-volume: u0 }
        (map-get? user-reputation user)
    )
)

;; Get invoice payment details
(define-read-only (get-invoice-payment (invoice-id uint))
    (map-get? invoice-payments invoice-id)
)

;; Get dispute details
(define-read-only (get-dispute (invoice-id uint))
    (map-get? disputes invoice-id)
)

;; Get platform statistics
(define-read-only (get-platform-stats (stat-name (string-ascii 32)))
    (default-to u0 (map-get? platform-stats stat-name))
)

;; Check if invoice is available for purchase
(define-read-only (is-invoice-available (invoice-id uint))
    (match (map-get? invoices invoice-id)
        invoice-data (and 
            (is-eq (get status invoice-data) STATUS_AVAILABLE)
            (not (is-invoice-expired (get due-date invoice-data)))
        )
        false
    )
)

;; Get current invoice ID counter
(define-read-only (get-next-invoice-id)
    (var-get next-invoice-id)
)

;; Get platform fee rate
(define-read-only (get-platform-fee-rate)
    (var-get platform-fee-rate)
)

;; Admin function to update platform fee
(define-public (update-platform-fee-rate (new-rate uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
        (asserts! (<= new-rate u1000) ERR_INVALID_AMOUNT) ;; Max 10%
        (var-set platform-fee-rate new-rate)
        (ok true)
    )
)

