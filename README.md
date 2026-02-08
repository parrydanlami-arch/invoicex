## Overview

InvoiceX is a decentralized marketplace for trading unpaid SME (Small and Medium Enterprise) invoices on the Stacks blockchain. The platform enables businesses to sell their outstanding invoices to investors, providing immediate cash flow while creating investment opportunities in trade finance.

## Features

### Core Functionality
- **Invoice Registration**: SMEs can register their unpaid invoices on the blockchain
- **Invoice Trading**: Investors can purchase invoices at a discount before their due date
- **Secure Payments**: Automated payment processing when invoices are settled
- **Reputation System**: Track payment history and reliability of invoice issuers
- **Dispute Resolution**: Built-in mechanisms for handling payment disputes

### Key Benefits
- **For SMEs**: Immediate cash flow from outstanding receivables
- **For Investors**: Earn returns by purchasing invoices at a discount
- **Transparency**: All transactions recorded on blockchain for full audit trail
- **Security**: Smart contract automation reduces counterparty risk

## Smart Contract Architecture

### Data Structures
- **Invoices**: Store invoice details, amount, due date, and status
- **Users**: Track SME and investor profiles with reputation scores
- **Trades**: Record all invoice purchase transactions
- **Payments**: Track invoice settlement and payment distribution

### Core Functions
- `create-invoice`: Register a new invoice for trading
- `buy-invoice`: Purchase an invoice at the listed price
- `pay-invoice`: Settle an invoice payment (debtor pays)
- `claim-payment`: Investor claims payment after invoice is settled
- `dispute-invoice`: Initiate dispute resolution process

## Usage

### For SMEs (Invoice Issuers)
1. Register an invoice with debtor details, amount, and due date
2. Set a discount price for immediate sale
3. Wait for investors to purchase
4. Receive immediate payment when invoice is sold

### For Investors
1. Browse available invoices on the marketplace
2. Evaluate risk based on SME reputation and invoice details
3. Purchase invoices at discount prices
4. Collect full payment when invoices are settled

## Technical Details

- **Blockchain**: Stacks (Bitcoin-secured)
- **Language**: Clarity smart contracts
- **Token Standard**: STX for payments
- **Security**: Multi-signature validation for large transactions

## Getting Started

### Prerequisites
- Clarinet CLI tool
- Stacks wallet
- STX tokens for gas fees

### Installation
```bash
git clone <repository>
cd invoicex
clarinet check
clarinet test
```

### Testing
```bash
clarinet test
```

## Contract Functions

### Public Functions
- `create-invoice(debtor, amount, due-date, discount-price)`
- `buy-invoice(invoice-id)`
- `pay-invoice(invoice-id)`
- `claim-payment(invoice-id)`
- `update-reputation(user, score-change)`

### Read-Only Functions
- `get-invoice(invoice-id)`
- `get-user-reputation(user)`
- `get-available-invoices()`
- `get-invoice-owner(invoice-id)`

## Security Features

- **Access Control**: Only authorized parties can perform specific actions
- **Payment Escrow**: Funds held in contract until invoice settlement
- **Dispute Timeouts**: Automatic resolution after timeout periods
- **Reputation Tracking**: Historical performance affects trading privileges

## Roadmap

- [ ] Multi-token support (USDA, other stablecoins)
- [ ] Insurance integration for invoice defaults
- [ ] Advanced analytics and reporting
- [ ] Mobile application interface
- [ ] Integration with traditional ERP systems

## License

MIT License - see LICENSE file for details

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests
5. Submit a pull request

## Support

For support and questions, please open an issue on GitHub or contact our team.