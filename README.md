# PolicyPulse

A decentralized platform for tracking regulatory impacts and creating synthetic derivatives based on policy outcomes on the Stacks blockchain.

## Overview

PolicyPulse enables users to track regulatory policies, vote on their potential impact, and create synthetic derivatives that allow participants to take positions on predicted policy outcomes. The platform combines decentralized governance with financial instruments to hedge against or speculate on regulatory changes.

## Features

- **Policy Tracking**: Create and track regulatory policies with detailed metadata including title, description, category, and settlement dates
- **Decentralized Impact Scoring**: Community-driven voting mechanism to assess policy impact on a scale of -100 to +100
- **Synthetic Derivatives**: Create derivative contracts based on policy outcomes with customizable strike impacts and expiry blocks
- **Position Management**: Open long or short positions on policy derivatives with collateral-backed trading
- **Automated Settlement**: Deterministic settlement mechanism for derivatives after expiry
- **Collateral Management**: Secure deposit and withdrawal system for user balances
- **Multi-Status Workflow**: Comprehensive policy lifecycle management (Proposed, Active, Implemented, Rejected)

## Technical Specifications

### Blockchain
- **Platform**: Stacks Blockchain
- **Smart Contract Language**: Clarity
- **Clarity Version**: 3
- **Epoch**: Latest

### Contract Architecture

#### Data Structures

**Policies**
- Unique policy ID with auto-incrementing nonce
- Policy metadata (title, description, category)
- Status tracking (Proposed, Active, Implemented, Rejected)
- Impact scoring from community votes
- Settlement date and final outcome recording

**Derivatives**
- Linked to specific policy IDs
- Customizable strike impact and premium
- Expiry block height for time-based settlement
- Volume tracking and settlement status

**Positions**
- User-specific positions per derivative
- Long/short position types
- Entry impact score and block height tracking
- Collateralized with user deposits

**Voting System**
- One vote per user per policy
- Impact votes ranging from -100 to +100
- Aggregated statistics with cumulative impact calculation
- Automatic average impact score updates

#### Constants

**Error Codes**
- `err-owner-only` (u100): Owner-restricted operation
- `err-not-found` (u101): Resource not found
- `err-already-exists` (u102): Resource already exists
- `err-invalid-params` (u103): Invalid parameters provided
- `err-insufficient-balance` (u104): Insufficient collateral balance
- `err-unauthorized` (u105): Unauthorized access
- `err-policy-not-active` (u106): Policy not in active status
- `err-position-exists` (u107): Position already exists

**Policy Statuses**
- `STATUS-PROPOSED` (u1): Initial proposal state
- `STATUS-ACTIVE` (u2): Active policy eligible for derivatives
- `STATUS-IMPLEMENTED` (u3): Policy implemented
- `STATUS-REJECTED` (u4): Policy rejected

**Platform Configuration**
- Platform fee: 100 basis points (1%)

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v2.0 or higher
- [Node.js](https://nodejs.org/) v16 or higher (for testing)
- Stacks wallet for deployment

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd PolicyPulse
```

2. Navigate to the contract directory:
```bash
cd PolicyPulse_contract
```

3. Install dependencies:
```bash
npm install
```

4. Run Clarinet checks:
```bash
clarinet check
```

5. Run tests:
```bash
clarinet test
```

## Usage Examples

### Creating a Policy

```clarity
(contract-call? .PolicyPulse create-policy
    "Carbon Tax Implementation"
    "Proposal to implement a $50/ton carbon tax on industrial emissions"
    "Environmental"
    u150000  ;; settlement block height
)
```

### Voting on Policy Impact

```clarity
(contract-call? .PolicyPulse vote-policy-impact
    u1   ;; policy-id
    75   ;; impact score: -100 to +100
)
```

### Creating a Derivative

```clarity
(contract-call? .PolicyPulse create-derivative
    u1                                    ;; policy-id
    "CARBON-TAX-DERIV-Q1"                ;; name
    50                                    ;; strike-impact
    u1000                                 ;; premium in micro-STX
    u160000                               ;; expiry-block
)
```

### Managing Collateral

```clarity
;; Deposit collateral
(contract-call? .PolicyPulse deposit u100000)

;; Withdraw collateral
(contract-call? .PolicyPulse withdraw u50000)
```

### Opening a Position

```clarity
(contract-call? .PolicyPulse open-position
    u1        ;; derivative-id
    true      ;; position-type (true = long, false = short)
    u10000    ;; amount
)
```

### Closing a Position

```clarity
(contract-call? .PolicyPulse close-position
    u1  ;; derivative-id
)
```

## Contract Functions Documentation

### Public Functions

#### Policy Management

**create-policy**
```clarity
(create-policy (title (string-ascii 256)) (description (string-ascii 1024))
               (category (string-ascii 64)) (settlement-date uint))
```
Creates a new regulatory policy proposal.
- Returns: Policy ID
- Requires: Non-empty title, settlement date in the future

**update-policy-status**
```clarity
(update-policy-status (policy-id uint) (new-status uint))
```
Updates the status of an existing policy.
- Authorization: Contract owner or policy creator
- Valid statuses: 1-4 (Proposed, Active, Implemented, Rejected)

**vote-policy-impact**
```clarity
(vote-policy-impact (policy-id uint) (impact-vote int))
```
Submit a vote on the predicted impact of a policy.
- Range: -100 to +100
- Restriction: One vote per user per policy
- Updates policy's average impact score

#### Derivative Management

**create-derivative**
```clarity
(create-derivative (policy-id uint) (name (string-ascii 128))
                   (strike-impact int) (premium uint) (expiry-block uint))
```
Creates a synthetic derivative contract based on a policy.
- Requires: Policy in ACTIVE status
- Returns: Derivative ID
- Expiry must be in the future

**settle-derivative**
```clarity
(settle-derivative (derivative-id uint) (final-outcome bool))
```
Settles a derivative after expiry.
- Authorization: Contract owner only
- Requires: Current block >= expiry block
- Sets final outcome for associated policy

#### Position Management

**open-position**
```clarity
(open-position (derivative-id uint) (position-type bool) (amount uint))
```
Opens a position on a derivative.
- position-type: true = long (bet on positive impact), false = short (bet on negative impact)
- Requires: Sufficient collateral (amount + premium)
- Restriction: One position per user per derivative

**close-position**
```clarity
(close-position (derivative-id uint))
```
Closes an existing position and calculates payout.
- Returns: Payout amount based on impact differential
- Automatically returns collateral plus profits/losses

#### Collateral Management

**deposit**
```clarity
(deposit (amount uint))
```
Deposits collateral into the user's account.
- Amount must be greater than zero

**withdraw**
```clarity
(withdraw (amount uint))
```
Withdraws collateral from the user's account.
- Requires: Sufficient balance

### Read-Only Functions

**get-policy**
```clarity
(get-policy (policy-id uint))
```
Retrieves policy details by ID.

**get-derivative**
```clarity
(get-derivative (derivative-id uint))
```
Retrieves derivative details by ID.

**get-position**
```clarity
(get-position (user principal) (derivative-id uint))
```
Retrieves a specific user's position.

**get-balance**
```clarity
(get-balance (user principal))
```
Retrieves a user's collateral balance.

**get-vote-stats**
```clarity
(get-vote-stats (policy-id uint))
```
Retrieves voting statistics for a policy.

**get-policy-nonce**
```clarity
(get-policy-nonce)
```
Returns the current policy nonce (total policies created).

**get-derivative-nonce**
```clarity
(get-derivative-nonce)
```
Returns the current derivative nonce (total derivatives created).

## Deployment Guide

### Local Development (Devnet)

1. Start Clarinet console:
```bash
clarinet console
```

2. Deploy the contract:
```clarity
::deploy
```

3. Test contract calls in the REPL

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`

2. Deploy to testnet:
```bash
clarinet deploy --testnet
```

3. Verify deployment:
```bash
clarinet contracts check --testnet
```

### Mainnet Deployment

1. Review and update `settings/Mainnet.toml` configuration

2. Ensure thorough testing on testnet

3. Deploy to mainnet:
```bash
clarinet deploy --mainnet
```

4. Verify contract on Stacks Explorer

## Security Notes

### Access Control
- Contract owner has exclusive rights to settle derivatives
- Policy creators and contract owner can update policy status
- Users can only manage their own positions and balances

### Economic Security
- All positions require collateral (position amount + premium)
- Collateral is locked until position is closed
- Payout calculations prevent negative balances
- One position per user per derivative prevents position manipulation

### Validation
- Settlement dates must be in the future
- Derivative expiry must be after creation block
- Impact votes restricted to -100 to +100 range
- Only one vote per user per policy
- Derivatives can only be created for active policies

### Known Limitations
- Position management is manual; automatic liquidation not implemented
- Premium collection occurs at position opening (no streaming payments)
- Impact scoring depends on voting participation
- Settlement requires manual owner intervention
- No oracle integration for external policy verification

### Best Practices
1. Always verify sufficient collateral before opening positions
2. Monitor policy impact scores before creating derivatives
3. Set realistic settlement dates aligned with policy timelines
4. Test all operations on devnet/testnet before mainnet deployment
5. Implement multi-signature controls for contract owner functions
6. Consider implementing time-locks for sensitive operations
7. Audit vote manipulation risks in low-participation scenarios

## Development

### Project Structure
```
PolicyPulse/
├── PolicyPulse_contract/
│   ├── contracts/
│   │   └── PolicyPulse.clar
│   ├── settings/
│   │   ├── Devnet.toml
│   │   ├── Testnet.toml
│   │   └── Mainnet.toml
│   ├── Clarinet.toml
│   ├── package.json
│   └── tsconfig.json
└── README.md
```

### Testing

Run comprehensive tests:
```bash
clarinet test
```

Check contract syntax and analysis:
```bash
clarinet check
clarinet analyze
```

### Configuration Files

- `Clarinet.toml`: Main project configuration
- `settings/Devnet.toml`: Local development settings
- `settings/Testnet.toml`: Testnet deployment configuration
- `settings/Mainnet.toml`: Production deployment configuration

## Contributing

Contributions are welcome. Please ensure:
1. All tests pass before submitting
2. Code follows Clarity best practices
3. Security considerations are documented
4. Function documentation is complete

## License

Review license terms before deployment or modification.

## Support

For issues, questions, or contributions, please open an issue in the repository.
