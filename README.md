# TasteChain

A supply chain protocol that tokenizes food product data and provenance, securing authenticity and safety proofs on-chain.

## Overview

TasteChain is a blockchain-based supply chain management system built on the Stacks blockchain using the Clarity smart contract language. It enables transparent tracking of food products from farm to table through immutable provenance records, certifications, and safety alerts.

The protocol leverages non-fungible tokens (NFTs) to represent individual food products, creating a unique digital identity for each item that travels through the supply chain. This approach ensures complete traceability and prevents counterfeiting.

## Features

### Product Tokenization
- Each food product is minted as a unique NFT (`food-product-nft`)
- Products include detailed metadata: name, category, origin location, harvest date, and batch ID
- Complete ownership tracking from creation to final delivery

### Supply Chain Tracking
- Seven distinct product statuses: Created, Harvested, Processed, Packaged, In-Transit, Delivered, Recalled
- Enforced status transitions ensure logical supply chain flow
- Event logging with environmental data (temperature, humidity)
- Full audit trail of all product movements and status changes

### Actor Management
- Five actor types: Farmer, Processor, Distributor, Retailer, Certifier
- Registration system with license verification
- Active/inactive status management
- Role-based access control for different operations

### Certification System
- Certifiers can issue certifications for products
- Certifications include type, validity period, and expiration
- Certification revocation capability
- On-chain verification of certification validity

### Safety and Recall Management
- Safety alert reporting with severity levels (1-5)
- Product recall functionality with reason documentation
- Complete alert history per product
- Immediate status updates upon recall

## Technical Specifications

| Specification | Value |
|---------------|-------|
| Blockchain | Stacks |
| Smart Contract Language | Clarity |
| Token Standard | SIP-009 Non-Fungible Token |
| Contract Version | 1.0.0 |

### Data Structures

**Product Data:**
- Name (string-utf8, max 100 characters)
- Category (string-utf8, max 50 characters)
- Origin Location (string-utf8, max 200 characters)
- Harvest Date (uint)
- Batch ID (string-utf8, max 50 characters)
- Status (uint, 1-7)
- Creator (principal)
- Current Holder (principal)
- Timestamps (created-at, last-updated)

**Actor Data:**
- Name (string-utf8, max 100 characters)
- Actor Type (uint, 1-5)
- Location (string-utf8, max 200 characters)
- License ID (string-utf8, max 50 characters)
- Active Status (bool)

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller lacks permission for the operation |
| u101 | ERR-PRODUCT-NOT-FOUND | Product ID does not exist |
| u102 | ERR-PRODUCT-ALREADY-EXISTS | Product already registered |
| u103 | ERR-INVALID-STATUS | Invalid status transition attempted |
| u104 | ERR-INVALID-INPUT | Invalid input parameters |
| u105 | ERR-TRANSFER-FAILED | NFT transfer operation failed |
| u106 | ERR-ACTOR-NOT-REGISTERED | Actor not registered in system |
| u107 | ERR-ACTOR-ALREADY-REGISTERED | Actor already exists |
| u108 | ERR-CERTIFICATION-NOT-FOUND | Certification ID not found |
| u109 | ERR-ALREADY-CERTIFIED | Product already has this certification |

### Product Status Codes

| Code | Status | Description |
|------|--------|-------------|
| u1 | Created | Product registered in system |
| u2 | Harvested | Product harvested from source |
| u3 | Processed | Product has been processed |
| u4 | Packaged | Product packaged for distribution |
| u5 | In-Transit | Product in transportation |
| u6 | Delivered | Product delivered to destination |
| u7 | Recalled | Product recalled from supply chain |

### Actor Type Codes

| Code | Type | Description |
|------|------|-------------|
| u1 | Farmer | Agricultural producer |
| u2 | Processor | Food processing facility |
| u3 | Distributor | Distribution and logistics |
| u4 | Retailer | Retail sales outlet |
| u5 | Certifier | Certification authority |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Node.js](https://nodejs.org/) (v16 or higher)
- npm or yarn package manager

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/TasteChain.git
cd TasteChain
```

2. Install dependencies:
```bash
cd TasteChain_contract
npm install
```

3. Verify the installation:
```bash
clarinet check
```

## Usage Examples

### Register as a Supply Chain Actor

```clarity
;; Register as a farmer
(contract-call? .TasteChain register-actor
    u"Green Valley Farms"
    u1
    u"California, USA"
    u"FARM-2024-001"
)

;; Register as a certifier
(contract-call? .TasteChain register-actor
    u"Organic Certifiers Inc"
    u5
    u"New York, USA"
    u"CERT-ORG-5521"
)
```

### Create a Food Product

```clarity
;; Create a new product (mints NFT)
(contract-call? .TasteChain create-product
    u"Organic Apples"
    u"Fruits"
    u"Yakima Valley, Washington"
    u12345
    u"BATCH-2024-APL-001"
)
;; Returns: (ok u1) - the new product ID
```

### Update Product Status

```clarity
;; Update status from Created to Harvested
(contract-call? .TasteChain update-product-status
    u1                              ;; product-id
    u2                              ;; new-status (Harvested)
    u"Processing Facility, Oregon"  ;; location
    u"Harvested at optimal ripeness" ;; notes
    (some 4)                        ;; temperature (Celsius)
    (some u65)                      ;; humidity (%)
)
```

### Transfer Product Ownership

```clarity
;; Transfer product to another registered actor
(contract-call? .TasteChain transfer-product
    u1
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7
)
```

### Certify a Product

```clarity
;; Add organic certification (certifier only)
(contract-call? .TasteChain certify-product
    u1
    u"USDA Organic"
    u"ORG-2024-12345"
    u52560  ;; validity period in blocks (~1 year)
)
```

### Report Safety Alert

```clarity
;; Report a contamination alert
(contract-call? .TasteChain report-safety-alert
    u1
    u"contamination"
    u4
    u"Potential E.coli contamination detected in batch"
)
```

### Query Product Information

```clarity
;; Get product details
(contract-call? .TasteChain get-product u1)

;; Verify product authenticity
(contract-call? .TasteChain verify-product-authenticity u1)

;; Check certification validity
(contract-call? .TasteChain is-certification-valid u1)

;; Get supply chain event history
(contract-call? .TasteChain get-product-event u1 u0)
(contract-call? .TasteChain get-product-event-count u1)
```

## Contract Functions Documentation

### Public Functions

#### Actor Management

| Function | Parameters | Description |
|----------|------------|-------------|
| `register-actor` | name, actor-type, location, license-id | Register a new supply chain participant |
| `deactivate-actor` | actor (principal) | Deactivate an actor (admin only) |

#### Product Management

| Function | Parameters | Description |
|----------|------------|-------------|
| `create-product` | name, category, origin-location, harvest-date, batch-id | Create and mint a new food product NFT |
| `update-product-status` | product-id, new-status, location, notes, temperature, humidity | Update product status and log event |
| `transfer-product` | product-id, recipient | Transfer product ownership to another actor |
| `recall-product` | product-id, reason | Recall a product from the supply chain |

#### Certification Management

| Function | Parameters | Description |
|----------|------------|-------------|
| `certify-product` | product-id, certification-type, certification-id, validity-period | Issue certification for a product |
| `revoke-certification` | cert-id | Revoke an existing certification |

#### Safety Management

| Function | Parameters | Description |
|----------|------------|-------------|
| `report-safety-alert` | product-id, alert-type, severity, description | Report a safety concern |

#### Administration

| Function | Parameters | Description |
|----------|------------|-------------|
| `transfer-ownership` | new-owner | Transfer contract ownership |

### Read-Only Functions

| Function | Parameters | Returns |
|----------|------------|---------|
| `get-product` | product-id | Product details tuple |
| `get-product-owner` | product-id | NFT owner principal |
| `get-actor` | actor (principal) | Actor details tuple |
| `get-product-event` | product-id, event-index | Event details tuple |
| `get-product-event-count` | product-id | Number of events |
| `get-certification` | cert-id | Certification details tuple |
| `get-product-certification-id` | product-id, cert-index | Certification ID |
| `get-product-cert-count` | product-id | Number of certifications |
| `is-certification-valid` | cert-id | Boolean validity check |
| `get-safety-alert` | product-id, alert-index | Alert details tuple |
| `get-product-alert-count` | product-id | Number of alerts |
| `get-total-products` | - | Total products created |
| `get-contract-owner` | - | Contract owner principal |
| `get-status-name` | status | Human-readable status string |
| `verify-product-authenticity` | product-id | Authenticity verification tuple |

## Deployment Guide

### Local Development

1. Start the Clarinet console:
```bash
cd TasteChain_contract
clarinet console
```

2. Run tests:
```bash
npm test
```

Or using Clarinet directly:
```bash
clarinet test
```

### Testnet Deployment

1. Configure your deployment settings in `settings/Testnet.toml`

2. Deploy to testnet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Configure your deployment settings in `settings/Mainnet.toml`

2. Ensure you have sufficient STX for deployment fees

3. Deploy to mainnet:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply --mainnet
```

## Security Notes

### Access Control
- Only registered and active actors can perform supply chain operations
- Certifications can only be issued by actors registered as Certifiers (type 5)
- Product recalls are restricted to the original creator or contract owner
- Contract ownership transfer is restricted to the current owner

### Data Integrity
- Status transitions are validated to prevent invalid state changes
- NFT ownership ensures atomic transfers with product data updates
- All events are immutably recorded with timestamps

### Input Validation
- Actor types must be within valid range (1-5)
- Severity levels for alerts must be within range (1-5)
- String inputs are bounded by maximum lengths

### Recommendations
- Implement off-chain identity verification for actor registration
- Use multi-signature wallets for contract ownership in production
- Regularly audit actor registrations and deactivate suspicious accounts
- Monitor safety alerts and respond promptly to high-severity issues
- Consider implementing time-locks for sensitive administrative operations

### Known Limitations
- Certification expiration is based on block height, not calendar time
- No built-in mechanism for resolving safety alerts
- Actor deactivation does not affect existing product holdings

## Project Structure

```
TasteChain/
├── README.md
├── .gitignore
└── TasteChain_contract/
    ├── Clarinet.toml
    ├── package.json
    ├── tsconfig.json
    ├── vitest.config.js
    ├── contracts/
    │   └── TasteChain.clar
    ├── settings/
    │   └── [deployment configurations]
    └── tests/
        └── [test files]
```

## License

This project is open source. See the LICENSE file for details.

## Contributing

Contributions are welcome. Please ensure all changes pass existing tests and include appropriate test coverage for new features.

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Run tests: `npm test`
5. Submit a pull request

## Support

For questions, issues, or feature requests, please open an issue on the GitHub repository.
