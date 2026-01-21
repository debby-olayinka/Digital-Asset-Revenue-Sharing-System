# Digital Asset Revenue Sharing System

A Clarity smart contract for managing digital asset transactions with automated revenue distribution on the Stacks blockchain.

## Overview

This contract enables creators to mint digital assets, track ownership, and automatically distribute commissions on every sale. It includes platform fee management, transaction history tracking, and flexible commission sharing.

## Key Features

- **Asset Minting**: Create digital assets with customizable commission rates (max 10%)
- **Automatic Commission Distribution**: Revenue automatically split between creator, seller, and platform
- **Transaction History**: Complete audit trail of all asset sales
- **Flexible Revenue Sharing**: Add multiple beneficiaries with custom allocation percentages
- **Secure Ownership**: Transfer and burn capabilities with authorization checks
- **Commission Withdrawals**: Creators can withdraw accumulated commissions anytime

## Core Functions

### Public Functions

#### `mint-asset`
```clarity
(mint-asset (asset-id uint) (commission-percentage uint))
```
Creates a new digital asset with specified commission rate. The caller becomes the originator and initial holder.
- **commission-percentage**: In basis points (e.g., 500 = 5%, max 1000 = 10%)

#### `transfer-asset`
```clarity
(transfer-asset (asset-id uint) (recipient principal))
```
Transfers asset ownership to another principal. Only the current holder can transfer.

#### `sell-asset`
```clarity
(sell-asset (asset-id uint) (purchaser principal) (cost uint))
```
Executes a sale with automatic commission and fee distribution:
- Originator receives commission percentage
- Platform receives service fee (default 2.5%)
- Seller receives remaining amount
- Ownership transfers to purchaser

#### `withdraw-commissions`
```clarity
(withdraw-commissions)
```
Withdraws all accumulated commissions for the calling principal.

#### `add-commission-beneficiary`
```clarity
(add-commission-beneficiary (asset-id uint) (beneficiary principal) (allocation uint))
```
Adds a beneficiary who will receive a share of future commissions. Only the originator can add beneficiaries.

#### `update-commission-percentage`
```clarity
(update-commission-percentage (asset-id uint) (new-percentage uint))
```
Updates the commission rate for an asset. Only the originator can modify.

#### `update-service-fee`
```clarity
(update-service-fee (new-fee uint))
```
Updates the platform service fee. Admin-only function (max 10%).

#### `burn-asset`
```clarity
(burn-asset (asset-id uint))
```
Permanently destroys an asset. Only the current holder can burn.

### Read-Only Functions

- `get-asset-metadata`: Retrieve asset details (originator, commission rate, sales count)
- `get-asset-holder`: Get current owner of an asset
- `get-account-balance`: Check accumulated commission balance
- `get-service-fee`: View current platform fee percentage
- `calculate-commission`: Calculate commission amount for a given price
- `get-transaction-history`: View details of a specific transaction

## Data Structures

### Asset Metadata
- `originator`: Creator's principal address
- `commission-percentage`: Revenue share on sales (basis points)
- `total-transactions`: Number of times sold
- `total-commissions`: Cumulative commissions earned

### Transaction History
- `vendor`: Seller's address
- `purchaser`: Buyer's address
- `cost`: Sale price
- `commission-paid`: Amount paid to originator
- `timestamp`: Block height when sold

## Error Codes

- `u100`: Admin-only operation
- `u101`: Asset not found
- `u102`: Unauthorized action
- `u103`: Invalid percentage (exceeds limits)
- `u104`: Asset already exists
- `u105`: Insufficient funds
- `u106`: Invalid recipient
- `u107`: Transfer failed

## Usage Example

```clarity
;; Mint a new asset with 5% commission
(contract-call? .digital-asset-revenue mint-asset u1 u500)

;; Sell the asset for 1000 STX
(contract-call? .digital-asset-revenue sell-asset u1 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 u1000)

;; Withdraw accumulated commissions
(contract-call? .digital-asset-revenue withdraw-commissions)
```

## Revenue Distribution Flow

For a 1000 STX sale with 5% commission and 2.5% platform fee:
1. **Originator**: 50 STX (5% commission)
2. **Platform**: 25 STX (2.5% service fee)
3. **Seller**: 925 STX (remaining amount)

## Security Features

- Ownership verification on all transfers and sales
- Commission caps to prevent exploitation (max 10%)
- Balance checks before transfers
- Prevention of self-transfers
- Duplicate asset ID protection

