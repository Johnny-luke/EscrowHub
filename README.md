# EscrowHub

A secure, decentralized escrow smart contract system for the Stacks blockchain that requires three-party approval (buyer, seller, and arbiter) for transaction completion.

## Overview

EscrowHub provides a trustless escrow mechanism where funds are held securely in a smart contract until all three parties—buyer, seller, and arbiter—approve the transaction. The arbiter serves as a neutral third party who can either approve the release of funds to the seller or initiate a refund to the buyer in case of disputes.

## Features

- **Three-Party Approval System**: Requires explicit approval from buyer, seller, and arbiter before releasing funds
- **Secure Fund Custody**: Funds are locked in the smart contract until conditions are met
- **Arbiter-Controlled Refunds**: Designated arbiter can initiate refunds to protect buyers
- **Flexible Cancellation**: Buyers can cancel before any approvals; arbiters can cancel anytime
- **Status Tracking**: Real-time tracking of escrow status (pending, completed, refunded, cancelled)
- **Transparent Approval State**: Query individual approval status for each party
- **Unique Escrow IDs**: Auto-incrementing nonce ensures unique identification for each escrow

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity
- **Version**: 1.0.0
- **Clarity Version**: 3
- **Token**: STX (native Stacks token)

### Contract Architecture

The contract implements a simple yet robust escrow system with the following components:

- **Data Structures**: Uses maps to store escrow details with unique IDs
- **Status Management**: Four distinct statuses for tracking escrow lifecycle
- **Access Control**: Role-based permissions for buyers, sellers, and arbiters
- **Error Handling**: Comprehensive error codes for all failure scenarios

### Escrow Statuses

- `status-pending (0)`: Escrow created, awaiting approvals
- `status-completed (1)`: All parties approved, funds released to seller
- `status-refunded (2)`: Arbiter initiated refund to buyer
- `status-cancelled (3)`: Escrow cancelled, funds returned to buyer

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity runtime and development tool
- Node.js (v14 or higher)
- Stacks wallet for deployment

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd EscrowHub
```

2. Navigate to the contract directory:
```bash
cd EscrowHub_contract
```

3. Install dependencies:
```bash
npm install
```

4. Verify the contract setup:
```bash
clarinet check
```

5. Run tests:
```bash
clarinet test
```

## Usage Examples

### Creating an Escrow

The buyer creates an escrow by specifying the seller, arbiter, and amount:

```clarity
;; Buyer creates escrow with 1000 STX
(contract-call? .EscrowHub create-escrow
  'ST1SELLER-ADDRESS
  'ST1ARBITER-ADDRESS
  u1000000000) ;; 1000 STX in microSTX

;; Returns: (ok u0) - escrow ID 0
```

### Approving an Escrow

Each party (buyer, seller, arbiter) must approve the escrow:

```clarity
;; Buyer approves escrow ID 0
(contract-call? .EscrowHub approve-escrow u0)

;; Seller approves escrow ID 0
(contract-call? .EscrowHub approve-escrow u0)

;; Arbiter approves escrow ID 0 (triggers automatic release)
(contract-call? .EscrowHub approve-escrow u0)

;; Returns: (ok true)
```

### Checking Escrow Status

Query the current state of an escrow:

```clarity
;; Get full escrow details
(contract-call? .EscrowHub get-escrow u0)

;; Get escrow status only
(contract-call? .EscrowHub get-escrow-status u0)

;; Get approval status for all parties
(contract-call? .EscrowHub get-approval-status u0)

;; Check if fully approved
(contract-call? .EscrowHub is-fully-approved u0)
```

### Refunding an Escrow

The arbiter can initiate a refund to the buyer:

```clarity
;; Arbiter refunds escrow ID 0
(contract-call? .EscrowHub refund-escrow u0)

;; Returns: (ok true)
;; Funds returned to buyer, status set to refunded
```

### Cancelling an Escrow

Cancel an escrow before approvals or by arbiter:

```clarity
;; Buyer cancels before any approvals
(contract-call? .EscrowHub cancel-escrow u0)

;; OR arbiter cancels at any time
(contract-call? .EscrowHub cancel-escrow u0)

;; Returns: (ok true)
;; Funds returned to buyer, status set to cancelled
```

## Contract Functions Documentation

### Public Functions

#### `create-escrow`

Creates a new escrow transaction.

**Parameters:**
- `seller` (principal): Address of the seller
- `arbiter` (principal): Address of the neutral arbiter
- `amount` (uint): Amount in microSTX to escrow

**Returns:** `(response uint uint)` - Escrow ID on success

**Requirements:**
- Amount must be greater than 0
- Buyer, seller, and arbiter must all be different addresses
- Buyer must have sufficient STX balance

**Example:**
```clarity
(create-escrow 'ST1SELLER 'ST1ARBITER u1000000000)
```

#### `approve-escrow`

Approves an escrow transaction from the caller's perspective.

**Parameters:**
- `escrow-id` (uint): The ID of the escrow to approve

**Returns:** `(response bool uint)` - Success status

**Requirements:**
- Caller must be buyer, seller, or arbiter
- Escrow must be in pending status
- Caller must not have already approved

**Note:** Automatically releases funds to seller when all three parties approve.

**Example:**
```clarity
(approve-escrow u0)
```

#### `release-funds`

Releases escrowed funds to the seller (called automatically after full approval).

**Parameters:**
- `escrow-id` (uint): The ID of the escrow

**Returns:** `(response bool uint)` - Success status

**Requirements:**
- All three parties must have approved
- Escrow must be in pending status

**Example:**
```clarity
(release-funds u0)
```

#### `refund-escrow`

Refunds escrowed funds to the buyer.

**Parameters:**
- `escrow-id` (uint): The ID of the escrow to refund

**Returns:** `(response bool uint)` - Success status

**Requirements:**
- Caller must be the arbiter
- Escrow must be in pending status

**Example:**
```clarity
(refund-escrow u0)
```

#### `cancel-escrow`

Cancels an escrow and returns funds to buyer.

**Parameters:**
- `escrow-id` (uint): The ID of the escrow to cancel

**Returns:** `(response bool uint)` - Success status

**Requirements:**
- Buyer can cancel only if no approvals have been made
- Arbiter can cancel at any time
- Escrow must be in pending status

**Example:**
```clarity
(cancel-escrow u0)
```

### Read-Only Functions

#### `get-escrow`

Retrieves complete escrow details.

**Parameters:**
- `escrow-id` (uint): The ID of the escrow

**Returns:** `(response (optional escrow-data) uint)` - Full escrow record

**Example:**
```clarity
(get-escrow u0)
```

#### `get-escrow-nonce`

Gets the current escrow nonce (next escrow ID).

**Returns:** `(response uint uint)` - Current nonce value

**Example:**
```clarity
(get-escrow-nonce)
```

#### `get-escrow-status`

Retrieves the status of an escrow.

**Parameters:**
- `escrow-id` (uint): The ID of the escrow

**Returns:** `(response uint uint)` - Status code (0-3)

**Example:**
```clarity
(get-escrow-status u0)
```

#### `get-approval-status`

Gets approval status for all three parties.

**Parameters:**
- `escrow-id` (uint): The ID of the escrow

**Returns:** `(response {buyer-approved: bool, seller-approved: bool, arbiter-approved: bool} uint)`

**Example:**
```clarity
(get-approval-status u0)
```

#### `is-fully-approved`

Checks if all three parties have approved.

**Parameters:**
- `escrow-id` (uint): The ID of the escrow

**Returns:** `(response bool uint)` - True if all approved

**Example:**
```clarity
(is-fully-approved u0)
```

## Deployment Guide

### Testnet Deployment

1. Configure your testnet settings in `EscrowHub_contract/settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply -p deployments/default.testnet-plan.yaml
```

3. Verify deployment:
```bash
clarinet deployments check --testnet
```

### Mainnet Deployment

1. Review and configure mainnet settings in `EscrowHub_contract/settings/Mainnet.toml`

2. Generate deployment plan:
```bash
clarinet deployments generate --mainnet
```

3. Review the deployment plan carefully

4. Deploy to mainnet:
```bash
clarinet deployments apply -p deployments/default.mainnet-plan.yaml
```

5. Verify the contract on [Stacks Explorer](https://explorer.stacks.co/)

### Using Clarinet Console

Test the contract interactively:

```bash
clarinet console
```

Then interact with the contract:
```clarity
(contract-call? .EscrowHub create-escrow 'ST1SELLER 'ST1ARBITER u1000000000)
(contract-call? .EscrowHub get-escrow u0)
```

## Security Notes

### Best Practices

1. **Arbiter Selection**: Choose a trusted, neutral third party as arbiter
2. **Amount Verification**: Always verify escrow amounts before approval
3. **Status Checks**: Check escrow status before taking any action
4. **Address Validation**: Ensure all participant addresses are correct before creating escrow
5. **Approval Finality**: Approvals cannot be revoked once given

### Security Features

- **Immutable Approvals**: Once a party approves, they cannot unapprove
- **Role-Based Access**: Only designated parties can perform specific actions
- **Atomic Transfers**: Fund transfers are atomic and cannot be partially executed
- **Status Protection**: Completed/refunded/cancelled escrows cannot be modified
- **Unique Participants**: Buyer, seller, and arbiter must all be different addresses

### Known Limitations

1. **No Timeout Mechanism**: Escrows do not automatically expire or timeout
2. **No Approval Revocation**: Parties cannot withdraw their approval once given
3. **Single Arbiter**: Only one arbiter per escrow (no multi-arbiter support)
4. **No Partial Releases**: Full amount must be released or refunded
5. **STX Only**: Contract only supports STX transfers, not other tokens

### Error Codes

- `u100`: Owner-only operation
- `u101`: Escrow not found
- `u102`: Escrow already exists
- `u103`: Unauthorized operation
- `u104`: Invalid amount (must be > 0)
- `u105`: Party already approved
- `u106`: Escrow already completed
- `u107`: Insufficient funds
- `u108`: Transfer failed
- `u109`: Invalid status

## Workflow Example

### Typical Escrow Flow

1. **Buyer** creates escrow with seller and arbiter addresses, depositing funds
2. **Seller** reviews escrow details and approves when ready to deliver
3. **Buyer** approves after receiving goods/services
4. **Arbiter** reviews the transaction and approves if both parties are satisfied
5. **System** automatically releases funds to seller upon full approval

### Dispute Resolution Flow

1. **Buyer** creates escrow and deposits funds
2. **Seller** approves escrow
3. **Buyer** reports issue and does not approve
4. **Arbiter** investigates the dispute
5. **Arbiter** either:
   - Approves to release funds to seller (if seller fulfilled obligations)
   - Refunds to buyer (if buyer's complaint is valid)

## Development

### Project Structure

```
EscrowHub/
├── EscrowHub_contract/
│   ├── contracts/
│   │   └── EscrowHub.clar          # Main contract
│   ├── settings/
│   │   ├── Devnet.toml             # Devnet configuration
│   │   ├── Testnet.toml            # Testnet configuration
│   │   └── Mainnet.toml            # Mainnet configuration
│   ├── Clarinet.toml               # Clarinet project config
│   └── package.json                # Node dependencies
└── README.md                        # This file
```

### Running Tests

Create test files in `tests/` directory and run:

```bash
clarinet test
```

### Local Development

Start a local Clarinet console for testing:

```bash
clarinet console
```

### Code Quality

Check contract syntax and analysis:

```bash
clarinet check
```

## Contributing

Contributions are welcome! Please ensure:

1. All tests pass
2. Code follows Clarity best practices
3. Documentation is updated
4. Security implications are considered

## License

This project is provided as-is for educational and commercial use.

## Support

For issues, questions, or contributions, please open an issue in the repository.

## Acknowledgments

Built with Clarity on the Stacks blockchain for secure, decentralized escrow transactions.
