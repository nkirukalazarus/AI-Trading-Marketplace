# AI Model Marketplace Smart Contract

A decentralized platform for trading machine learning model access licenses, built on the Stacks blockchain using Clarity smart contract language.

## Overview

This smart contract enables AI and ML practitioners to monetize their trained models by offering time-based licenses to users. The platform handles automated payments, license management, and commission distribution while maintaining full transparency through on-chain verification.

## Key Features

### Model Registration
- Register AI/ML models with comprehensive metadata
- Set custom pricing and license duration
- Include technical specifications (version, hash, file size, accuracy)
- Control model availability status

### License Management
- Purchase time-based access licenses
- Extend existing licenses
- Transfer licenses to other users
- Automatic expiration tracking

### Financial Operations
- Automated payment distribution between creators and platform
- Platform commission system (default 2.5%)
- Revenue tracking per model
- Global marketplace volume statistics

### Access Control
- Validate user access rights
- Batch license verification
- Creator ownership verification
- Administrative moderation capabilities

## Constants

### Error Codes
- `ERR-UNAUTHORIZED-ACCESS (u100)` - Caller lacks required permissions
- `ERR-RESOURCE-NOT-FOUND (u101)` - Model or license does not exist
- `ERR-DUPLICATE-ENTRY (u102)` - Resource already exists
- `ERR-INSUFFICIENT-PAYMENT (u103)` - Payment amount too low
- `ERR-LICENSE-EXPIRED (u104)` - License has expired
- `ERR-ACCESS-DENIED (u105)` - Operation not permitted
- `ERR-INVALID-PARAMETERS (u106)` - Invalid input parameters
- `ERR-SERVICE-UNAVAILABLE (u107)` - Marketplace is paused
- `ERR-PAYMENT-TRANSFER-FAILED (u108)` - Payment transfer error

### Economic Parameters
- **Platform Fee Rate**: 2.5% (250 basis points)
- **Maximum Platform Fee**: 10% (1000 basis points)
- **License Transfer Cost**: 0.05 STX (50,000 microSTX)
- **Minimum Model Price**: 0.001 STX (1,000 microSTX)

### Duration Constraints
- **Minimum License Duration**: 144 blocks (approximately 1 day)
- **Maximum License Duration**: 52,560 blocks (approximately 1 year)

### Technical Limits
- **Maximum Model File Size**: 1 GB (1,000,000,000 bytes)
- **Maximum Accuracy Score**: 10,000 basis points (100%)

## Core Functions

### Model Registration

#### create-model-listing
Register a new AI model in the marketplace.

**Parameters:**
- `model-title` (string-ascii 64) - Model name
- `model-description` (string-ascii 256) - Detailed description
- `license-price` (uint) - Price per license in microSTX
- `license-duration-blocks` (uint) - License validity period
- `version-string` (string-ascii 16) - Model version
- `content-hash` (string-ascii 64) - SHA256 hash for verification
- `file-size-bytes` (uint) - Model file size
- `performance-accuracy` (uint) - Accuracy score in basis points

**Returns:** Model identifier (uint)

**Validations:**
- Marketplace must be operational
- All parameters must meet format and range requirements
- Caller becomes the model owner

### License Operations

#### purchase-model-license
Purchase a new license for a registered model.

**Parameters:**
- `model-identifier` (uint) - ID of the model to license

**Returns:** License expiration block height (uint)

**Validations:**
- Model must exist and be available
- Buyer cannot already have an active license
- Buyer cannot be the model creator
- Payment must be successful

**Payment Distribution:**
- Creator receives: `license-price - platform-commission`
- Platform receives: `platform-commission`

#### extend-model-license
Extend an existing license for continued access.

**Parameters:**
- `model-identifier` (uint) - ID of the licensed model

**Returns:** New expiration block height (uint)

**Requirements:**
- Caller must have an existing active license
- Model must still be available

#### transfer-model-license
Transfer an active license to another user.

**Parameters:**
- `model-identifier` (uint) - ID of the licensed model
- `new-license-holder` (principal) - Recipient address

**Returns:** Success boolean

**Fees:** 0.05 STX transfer fee paid to platform

**Requirements:**
- License must be active and not expired
- Recipient cannot already have a license
- Cannot transfer to self

### Model Management

#### modify-model-listing
Update model information and pricing.

**Parameters:**
- `model-identifier` (uint) - Model ID to update
- `updated-title` (string-ascii 64) - New title
- `updated-description` (string-ascii 256) - New description
- `updated-price` (uint) - New license price

**Authorization:** Only model owner can update

**Note:** Technical specifications cannot be changed to maintain integrity

#### change-model-availability
Toggle model availability on/off in the marketplace.

**Parameters:**
- `model-identifier` (uint) - Model ID to toggle

**Returns:** New availability status (bool)

**Authorization:** Only model owner can toggle

### Read-Only Functions

#### get-model-by-id
Retrieve complete model registration information.

**Parameters:**
- `model-identifier` (uint) - Model ID to query

**Returns:** Optional model record with all metadata

#### get-user-license-info
Check license status for a specific user and model.

**Parameters:**
- `model-identifier` (uint) - Model ID
- `license-holder` (principal) - User address

**Returns:** Optional license record with expiration and payment data

#### is-license-currently-valid
Validate if a license is active and not expired.

**Parameters:**
- `model-identifier` (uint) - Model ID
- `license-holder` (principal) - User address

**Returns:** Boolean indicating validity

#### get-comprehensive-model-analytics
Retrieve all data for a model including financials and performance.

**Parameters:**
- `model-identifier` (uint) - Model ID

**Returns:** Combined analytics object with:
- Model registration information
- Revenue and financial metrics
- Technical specifications
- Average revenue per sale

#### validate-user-access
Comprehensive access validation for authorization checks.

**Parameters:**
- `model-identifier` (uint) - Model ID
- `user-principal` (principal) - User address

**Returns:** Access status object with:
- Model existence confirmation
- Model availability status
- License validity
- Creator status
- Overall access grant decision

#### get-marketplace-statistics
Retrieve global marketplace metrics.

**Returns:** Statistics object with:
- Total registered models
- Cumulative trading volume
- Current commission rate
- Marketplace operational status

### Administrative Functions

#### update-commission-rate
Adjust the platform commission percentage.

**Parameters:**
- `new-percentage` (uint) - New commission in basis points

**Authorization:** Contract administrator only

**Constraint:** Cannot exceed 10% (1000 basis points)

#### toggle-marketplace-status
Enable or disable marketplace operations.

**Authorization:** Contract administrator only

**Use Case:** Emergency pause for maintenance or security issues

#### administrative-disable-model
Forcibly disable a model listing.

**Parameters:**
- `model-identifier` (uint) - Model to disable

**Authorization:** Contract administrator only

**Use Case:** Content moderation or policy violations

#### emergency-fund-withdrawal
Withdraw contract balance in exceptional circumstances.

**Parameters:**
- `withdrawal-amount` (uint) - Amount in microSTX

**Authorization:** Contract administrator only

**Warning:** Should only be used for contract recovery scenarios

## Data Structures

### registered-ai-models
Stores core model metadata and ownership.

**Key:** `{ model-identifier: uint }`

**Value:**
```clarity
{
  model-owner: principal,
  model-title: (string-ascii 64),
  model-description: (string-ascii 256),
  license-price: uint,
  license-duration-blocks: uint,
  is-available: bool,
  registration-block: uint,
  total-purchases: uint
}
```

### user-model-licenses
Tracks active and expired licenses.

**Key:** `{ model-identifier: uint, license-holder: principal }`

**Value:**
```clarity
{
  expiration-block: uint,
  purchase-block: uint,
  payment-amount: uint,
  is-active: bool
}
```

### model-technical-data
Stores technical specifications and verification data.

**Key:** `{ model-identifier: uint }`

**Value:**
```clarity
{
  version-string: (string-ascii 16),
  content-hash: (string-ascii 64),
  file-size-bytes: uint,
  performance-accuracy: uint
}
```

### model-financial-metrics
Tracks revenue and financial performance.

**Key:** `{ model-identifier: uint }`

**Value:**
```clarity
{
  accumulated-revenue: uint,
  current-active-licenses: uint,
  collected-platform-fees: uint
}
```

## Usage Examples

### Registering a New Model

```clarity
(contract-call? .ai-marketplace create-model-listing
  "GPT-Style Language Model"
  "A transformer-based language model trained on diverse text corpus with 125M parameters"
  u5000000  ;; 5 STX per license
  u4320     ;; 30 days license duration
  "v1.2.3"
  "a3f5b2c8d9e1f0a2b3c4d5e6f7a8b9c0d1e2f3a4b5c6d7e8f9a0b1c2d3e4f5a6"
  u524288000  ;; 500 MB
  u9500       ;; 95% accuracy
)
```

### Purchasing a License

```clarity
(contract-call? .ai-marketplace purchase-model-license u1)
```

### Checking Access Rights

```clarity
(contract-call? .ai-marketplace validate-user-access u1 tx-sender)
```

### Viewing Model Analytics

```clarity
(contract-call? .ai-marketplace get-comprehensive-model-analytics u1)
```

## Security Considerations

### Access Control
- Only model owners can modify their listings
- Only administrators can access governance functions
- License transfers prevent double-spending through deletion and recreation

### Payment Security
- Payments are atomic with license creation
- Failed transfers revert the entire transaction
- Platform commission calculated consistently

### Data Integrity
- Technical specifications are immutable after registration
- Content hashes enable off-chain verification
- Block height timestamps provide audit trail

### Validation
- Comprehensive input validation on all parameters
- Range checks prevent overflow and invalid states
- String length validation prevents abuse

## Governance

The contract administrator has the following capabilities:

1. **Commission Adjustment** - Modify platform fees within allowed limits
2. **Emergency Pause** - Temporarily disable marketplace operations
3. **Content Moderation** - Disable models violating policies
4. **Fund Recovery** - Emergency withdrawal for contract issues

## Integration Guidelines

### Off-Chain Components Required

1. **Model Storage** - IPFS or decentralized storage for actual model files
2. **Content Hash Verification** - Validate model integrity using stored hashes
3. **Access Control Layer** - Verify on-chain licenses before serving models
4. **Payment Interface** - Wallet integration for STX transfers

### Recommended Workflow

1. Upload model to decentralized storage
2. Calculate content hash (SHA256)
3. Register model on-chain with metadata
4. Users purchase licenses through contract
5. Off-chain service validates license before serving model
6. Extend or transfer licenses as needed

## License Lifecycle

1. **Registration** - Creator lists model with pricing and duration
2. **Purchase** - User buys license, receives expiration block
3. **Active Period** - User has access until expiration block
4. **Expiration** - License becomes invalid at expiration block
5. **Extension** - User can renew before or after expiration
6. **Transfer** - Active licenses can be transferred to others

## Economic Model

### Revenue Distribution
- **Creator Share**: 97.5% of license price (default)
- **Platform Share**: 2.5% of license price (default)

### Secondary Market
- License transfers incur 0.05 STX fee
- Enables peer-to-peer license trading
- Original creator receives no additional payment on transfers

### Pricing Strategy
- Minimum price prevents spam listings
- Creators set their own prices
- Duration-based pricing model

## Technical Notes

### Block Time Assumptions
- Average block time: ~10 minutes
- Used for duration calculations
- Actual block times may vary

### Gas Optimization
- Batch operations for multiple license checks
- Efficient map lookups with composite keys
- Minimal state updates per transaction

### Upgrade Path
- Contract is immutable once deployed
- New versions require new deployment
- Consider migration strategy for existing data