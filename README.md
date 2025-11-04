
A decentralized emergency loan platform that enables users to access small, quick loans backed by community guarantors. The system operates on a trust-based model where community members can provide guarantees for borrowers, creating a peer-to-peer lending network without traditional credit checks.

## Overview

The Emergency Loan Wallet allows users to request urgent financial assistance in the form of STX tokens. Community members can back these requests by pledging collateral, and borrowers receive funds based on the accumulated guarantees. The system tracks all loans, repayments, and guarantor contributions to maintain transparency and accountability.

## Core Features

### For Borrowers
- **Request Emergency Loans**: Submit loan requests with specified amounts and repayment periods
- **Flexible Terms**: Define your own loan duration (in blocks)
- **Track Status**: Monitor your active loans and repayment progress
- **Build Reputation**: Successful repayments improve your borrowing history

### For Guarantors
- **Support Community Members**: Back loan requests by providing collateral
- **Earn Returns**: Receive interest when loans are repaid on time
- **Risk Management**: Collateral is only at risk if borrowers default
- **Withdrawal Options**: Reclaim guarantees when loans are repaid

### System Features
- **Interest Calculation**: Automatic interest computation based on loan amount and duration
- **Default Handling**: Systematic distribution of collateral when loans default
- **Transparent Tracking**: All loan activities recorded on-chain
- **Multi-Guarantor Support**: Multiple community members can back a single loan

## Contract Architecture

The smart contract manages:
- Loan request creation and funding
- Guarantor collateral deposits
- Loan disbursement when fully guaranteed
- Repayment processing with interest distribution
- Default handling and collateral redistribution

## Key Functions

- `request-loan`: Create a new emergency loan request
- `guarantee-loan`: Pledge collateral to back a loan request
- `disburse-loan`: Release funds to borrower when fully guaranteed
- `repay-loan`: Make repayment with interest
- `handle-default`: Process defaulted loans and distribute collateral
- `withdraw-guarantee`: Remove guarantee after loan completion

## Interest Model

The platform uses a time-based interest calculation:
- Base rate: 5% per 10,000 blocks
- Proportional scaling for different durations
- Interest split between guarantors based on contribution percentage

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Basic understanding of Clarity smart contracts

### Installation

```bash
# Clone the project
git clone <repository-url>

# Navigate to project directory
cd emergency-loan-wallet

# Check contract syntax
clarinet check

# Run tests
npm test
```

## Usage Example

1. **Request a Loan**: Borrower calls `request-loan` with desired amount and duration
2. **Community Backing**: Guarantors call `guarantee-loan` to pledge collateral
3. **Loan Activation**: Once fully guaranteed, `disburse-loan` transfers funds to borrower
4. **Repayment**: Borrower calls `repay-loan` to settle debt with interest
5. **Guarantor Withdrawal**: Guarantors retrieve collateral plus earned interest

## Security Considerations

- All collateral held in contract until loan resolution
- Borrowers cannot access funds until full guarantee reached
- Automatic collateral forfeiture on default protects system integrity
- Read-only functions for transparent status checking

## Development

Built with Clarity for the Stacks blockchain. The contract emphasizes simplicity and security, avoiding complex cross-contract interactions while maintaining full functionality.

## License

MIT
