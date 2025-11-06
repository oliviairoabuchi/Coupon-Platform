# Digital Promotional Voucher System Smart Contract

A comprehensive blockchain-based solution for creating, managing, and tracking promotional discount vouchers on the Stacks blockchain using Clarity smart contract language.

## Overview

This smart contract provides businesses with a complete voucher management system that supports percentage-based and fixed-amount discounts, temporal validity controls, usage restrictions, access permissions, minimum purchase thresholds, and comprehensive audit capabilities for business analytics and compliance reporting.

## Features

### Core Functionality

- **Multiple Discount Types**: Support for both percentage-based and fixed-amount discounts
- **Temporal Controls**: Set campaign start and expiration times using block heights
- **Usage Restrictions**: Configure maximum redemption limits per campaign
- **Access Permissions**: Grant or revoke access to specific users for exclusive campaigns
- **Purchase Thresholds**: Set minimum purchase amounts required for voucher redemption
- **Campaign Management**: Activate, suspend, resume, and extend campaigns dynamically
- **Audit Trail**: Complete tracking of all administrative actions and redemptions

### Administrative Functions

- Create and configure promotional campaigns
- Modify user access permissions
- Suspend and resume active campaigns
- Reset redemption counters
- Extend campaign duration
- Adjust minimum purchase thresholds
- Transfer platform ownership

## Technical Specifications

### Constants

**Error Codes:**
- `ERR-UNAUTHORIZED-ACCESS (u100)`: Caller lacks administrative privileges
- `ERR-VOUCHER-CODE-NOT-FOUND (u101)`: Voucher code does not exist
- `ERR-CAMPAIGN-TIME-EXPIRED (u102)`: Campaign has passed expiration block
- `ERR-REDEMPTION-LIMIT-EXCEEDED (u103)`: Maximum redemptions reached
- `ERR-INVALID-INPUT-PARAMETERS (u104)`: Invalid function parameters provided
- `ERR-DUPLICATE-VOUCHER-CODE (u105)`: Voucher code already exists
- `ERR-PERMISSION-DENIED (u106)`: User lacks access permission
- `ERR-CAMPAIGN-NOT-ACTIVE (u107)`: Campaign is currently suspended
- `ERR-PURCHASE-THRESHOLD-NOT-MET (u108)`: Transaction amount below minimum

**Discount Types:**
- `discount-percentage-type (u0)`: Percentage-based discount calculation
- `discount-fixed-amount-type (u1)`: Fixed amount discount calculation

**Business Constraints:**
- `unlimited-redemptions (u0)`: Indicates no redemption limit
- `maximum-percentage-discount (u100)`: Maximum allowed percentage discount
- `batch-operation-limit (u200)`: Maximum batch operation size

## Data Structures

### Promotional Campaigns Map

Stores core campaign configuration:
- `discount-value`: Discount amount (percentage or fixed)
- `expiration-block-height`: Campaign expiration block
- `maximum-redemption-count`: Total allowed redemptions
- `current-redemption-count`: Current redemption count
- `minimum-purchase-amount`: Minimum purchase requirement
- `campaign-active-status`: Active/suspended status
- `discount-calculation-type`: Percentage or fixed discount
- `campaign-start-block`: Campaign creation block
- `campaign-creator`: Principal who created campaign

### Customer Usage History Map

Tracks individual user redemptions:
- `total-redemptions-by-user`: User's total redemptions for campaign
- `initial-redemption-block`: First redemption block height
- `most-recent-redemption-block`: Latest redemption block height

### Campaign Access Permissions Map

Manages granular access control:
- `access-granted`: Permission status
- `permission-grant-block`: Block when permission was granted
- `permission-granted-by`: Administrator who granted permission

### Platform Audit Trail Map

Records administrative activities:
- `administrative-action`: Type of action performed
- `affected-voucher-code`: Campaign affected by action
- `action-timestamp-block`: Block height of action

## Public Functions

### Administrative Functions

#### initialize-campaign

Creates a new promotional voucher campaign.

```clarity
(initialize-campaign 
  (voucher-code (string-ascii 32))
  (type-identifier uint)
  (discount-value uint)
  (duration-in-blocks uint)
  (redemption-limit uint)
  (purchase-threshold uint))
```

**Parameters:**
- `voucher-code`: Unique campaign identifier (1-32 characters)
- `type-identifier`: Discount type (0 for percentage, 1 for fixed)
- `discount-value`: Discount amount (0-100 for percentage, any positive for fixed)
- `duration-in-blocks`: Campaign duration in blockchain blocks
- `redemption-limit`: Maximum redemptions (0 for unlimited)
- `purchase-threshold`: Minimum purchase amount required

**Returns:** `(ok true)` on success

#### modify-access-permissions

Grant or revoke user access to specific campaigns.

```clarity
(modify-access-permissions 
  (voucher-code (string-ascii 32))
  (target-user principal)
  (grant-permission bool))
```

#### suspend-campaign

Temporarily deactivate a campaign.

```clarity
(suspend-campaign (voucher-code (string-ascii 32)))
```

#### resume-campaign

Reactivate a suspended campaign.

```clarity
(resume-campaign (voucher-code (string-ascii 32)))
```

#### clear-redemption-counter

Reset campaign redemption count to zero.

```clarity
(clear-redemption-counter (voucher-code (string-ascii 32)))
```

#### prolong-campaign-duration

Extend campaign expiration by additional blocks.

```clarity
(prolong-campaign-duration 
  (voucher-code (string-ascii 32))
  (extension-blocks uint))
```

#### adjust-purchase-threshold

Modify minimum purchase requirement.

```clarity
(adjust-purchase-threshold 
  (voucher-code (string-ascii 32))
  (new-threshold uint))
```

#### delegate-platform-control

Transfer platform administration to new owner.

```clarity
(delegate-platform-control (new-administrator principal))
```

### User Functions

#### process-voucher-redemption

Redeem a voucher and calculate discount.

```clarity
(process-voucher-redemption 
  (voucher-code (string-ascii 32))
  (transaction-amount uint))
```

**Parameters:**
- `voucher-code`: Campaign identifier to redeem
- `transaction-amount`: Total purchase amount

**Returns:** `(ok discount-amount)` with calculated discount value

**Validates:**
- Campaign is active and not expired
- Redemption limit not exceeded
- Purchase meets minimum threshold
- User has required permissions

## Read-Only Functions

### fetch-campaign-analytics

Retrieve comprehensive campaign statistics and configuration.

```clarity
(fetch-campaign-analytics (voucher-code (string-ascii 32)))
```

**Returns:**
- Complete campaign configuration
- Current redemption statistics
- Remaining blocks until expiry
- Redemption utilization percentage

### verify-customer-eligibility

Check if customer can redeem a specific voucher.

```clarity
(verify-customer-eligibility 
  (voucher-code (string-ascii 32))
  (customer-wallet principal)
  (transaction-amount uint))
```

**Returns:**
- Overall eligibility status
- Detailed validation breakdown
- Customer redemption history

### fetch-customer-history

Retrieve user's redemption history for a campaign.

```clarity
(fetch-customer-history 
  (voucher-code (string-ascii 32))
  (customer-wallet principal))
```

### calculate-discount-preview

Calculate discount without processing redemption.

```clarity
(calculate-discount-preview 
  (voucher-code (string-ascii 32))
  (transaction-amount uint))
```

**Returns:**
- Calculated discount amount
- Final transaction price
- Effective discount percentage
- Threshold status

### fetch-platform-statistics

Retrieve system-wide statistics.

```clarity
(fetch-platform-statistics)
```

**Returns:**
- Current administrator
- Total campaigns created
- Total redemptions processed
- Current block height

### fetch-audit-record

Retrieve specific audit trail entry.

```clarity
(fetch-audit-record 
  (audit-block-height uint)
  (acting-administrator principal))
```

## Usage Examples

### Creating a Percentage Discount Campaign

```clarity
;; Create a 20% discount voucher valid for 1000 blocks
;; Maximum 100 redemptions, minimum purchase 1000 units
(initialize-campaign 
  "SUMMER2024" 
  u0 
  u20 
  u1000 
  u100 
  u1000)
```

### Creating a Fixed Amount Discount Campaign

```clarity
;; Create a 50 unit discount voucher valid for 2000 blocks
;; Unlimited redemptions, no minimum purchase
(initialize-campaign 
  "WELCOME50" 
  u1 
  u50 
  u2000 
  u0 
  u0)
```

### Redeeming a Voucher

```clarity
;; Redeem voucher for 5000 unit purchase
(process-voucher-redemption "SUMMER2024" u5000)
;; Returns: (ok u1000) - 20% discount on 5000 = 1000 units
```

### Checking Eligibility

```clarity
;; Check if user can redeem voucher
(verify-customer-eligibility 
  "SUMMER2024" 
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 
  u5000)
```

## Security Considerations

### Access Control

- All administrative functions require caller to be platform administrator
- Permission system allows granular user access control
- Ownership transfer function enables secure administration handoff

### Validation

- Comprehensive input validation on all parameters
- Duplicate voucher code prevention
- Principal address format validation
- Discount value range checking based on type

### Audit Trail

- All administrative actions logged with block height and administrator
- Complete redemption history maintained per user
- Platform-wide statistics tracking

## Deployment

1. Deploy contract to Stacks blockchain
2. Contract deployer automatically becomes platform administrator
3. Administrator can create campaigns and manage system
4. Users can redeem vouchers based on configured permissions

## Best Practices

### Campaign Creation

- Use descriptive voucher codes (alphanumeric, up to 32 characters)
- Set appropriate expiration times considering block time
- Configure redemption limits to control campaign budget
- Set minimum purchase thresholds to ensure profitability

### Campaign Management

- Monitor redemption rates using analytics functions
- Extend duration for successful campaigns
- Suspend campaigns if issues detected
- Reset counters for campaign relaunches

### User Experience

- Check eligibility before attempting redemption
- Preview discount calculations for transparency
- Track customer history for personalized offers

## Limitations

- Maximum voucher code length: 32 ASCII characters
- Percentage discounts capped at 100%
- Block height-based expiration (not timestamp)
- No built-in payment processing (discount calculation only)