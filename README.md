
A blockchain-based lending platform that allows small and medium enterprises (SMEs) to unlock working capital by borrowing against their tokenized inventory assets.

## Overview

This protocol bridges traditional inventory management with decentralized finance, enabling businesses to tokenize their physical inventory and use it as collateral for obtaining loans. The system tracks inventory valuations, manages loan-to-value ratios, and handles repayment schedules with automated liquidation mechanisms.

## Core Features

### Inventory Tokenization
- Register physical inventory items on-chain with unique identifiers
- Track quantity, unit valuation, and total worth
- Update inventory status (active, pledged, liquidated)
- Maintain ownership records and transfer history

### Collateralized Lending
- Request loans by pledging tokenized inventory
- Automated loan-to-value ratio calculations (60% LTV)
- Interest accrual based on configurable rates
- Flexible repayment scheduling

### Risk Management
- Real-time collateral health monitoring
- Inventory revaluation capabilities
- Automated liquidation triggers for undercollateralized positions
- Configurable liquidation thresholds

### Loan Lifecycle
- Application and approval workflow
- Disbursement tracking
- Partial and full repayment processing
- Collateral release upon completion

## Technical Architecture

The protocol operates through a single, self-contained smart contract that manages:
- Inventory registration and metadata
- Loan origination and terms
- Payment processing and accounting
- Liquidation procedures
- Administrative controls

## Usage Workflow

1. **Business Registration**: SME registers on platform as borrower
2. **Inventory Tokenization**: Physical inventory converted to on-chain tokens
3. **Loan Application**: Business requests loan against pledged inventory
4. **Collateral Lock**: Inventory locked as collateral upon approval
5. **Fund Disbursement**: Loan amount transferred to borrower
6. **Repayment**: Business makes scheduled payments with interest
7. **Collateral Release**: Inventory unlocked after full repayment

## Key Parameters

- Maximum Loan-to-Value: 60%
- Interest Rate: 12% annually (calculated per block)
- Liquidation Threshold: 75% collateralization ratio
- Minimum Loan Amount: 1,000 micro-units
- Maximum Loan Duration: 52,560 blocks (~1 year)

## Security Model

- Only inventory owners can pledge their assets
- Loans cannot exceed safe collateralization ratios
- Borrowers cannot transfer pledged inventory
- Administrative functions restricted to contract owner
- All state changes emit verifiable events

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Basic understanding of Clarity smart contracts
- STX tokens for testing

### Installation

```bash
# Clone and navigate to project
cd inventory-finance-protocol

# Verify contract syntax
clarinet check

# Run test suite
clarinet test
```

### Configuration

Edit `Clarinet.toml` to adjust deployment settings and network parameters.

## Contract Functions

### Public Functions
- `register-inventory`: Tokenize physical inventory
- `update-inventory-value`: Adjust valuations
- `request-loan`: Apply for collateralized loan
- `repay-loan`: Make loan payments
- `liquidate-loan`: Trigger liquidation of undercollateralized loans

### Read-Only Functions
- `get-inventory`: Retrieve inventory details
- `get-loan`: Fetch loan information
- `calculate-loan-health`: Check collateralization status
- `get-max-loan-amount`: Determine borrowing capacity

## Use Cases

- **Manufacturing SMEs**: Borrow against raw materials or finished goods
- **Retail Businesses**: Access working capital using store inventory
- **Wholesale Distributors**: Leverage stock for operational expenses
- **Agricultural Enterprises**: Collateralize harvested crops or supplies

## Development Status

This protocol is built for testing and demonstration purposes. Production deployment requires additional auditing, regulatory compliance review, and integration with physical inventory verification systems.

## License

MIT License - See LICENSE file for details
