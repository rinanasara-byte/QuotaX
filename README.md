## Overview

QuotaX is a decentralized smart contract system for managing and enforcing import trade quotas on the blockchain. It provides transparent, immutable tracking of import allocations, ensuring compliance with trade limits across multiple products and importers.

## Features

- **Quota Management**: Create and configure import quotas for different product categories
- **Allocation Tracking**: Monitor quota usage in real-time with immutable records
- **Multi-Importer Support**: Manage multiple importers with individual allocations
- **Compliance Enforcement**: Automatic validation prevents quota violations
- **Authority Control**: Admin controls for quota creation and management
- **Transparent Auditing**: Full blockchain-based audit trail of all quota usage

## Core Functionality

### Quota Administration
- Create new product quotas with maximum limits
- Set quota periods (annual, quarterly, etc.)
- Update quota parameters
- Enable/disable quotas

### Importer Operations
- Request quota allocations
- Register imports against allocated quotas
- Check remaining quota balance
- View allocation history

### Monitoring & Compliance
- Real-time quota utilization tracking
- Automatic over-quota prevention
- Historical usage reports
- Multi-product quota management

## Use Cases

- **Government Trade Agencies**: Enforce national import limits
- **Industry Regulators**: Manage sector-specific quotas
- **Trade Associations**: Coordinate member allocations
- **Customs Authorities**: Verify import compliance at borders

## Technical Details

- **Language**: Clarity Smart Contract
- **Blockchain**: Stacks
- **Testing**: Clarinet Framework
- **Data Structure**: Map-based storage for efficient lookups

## Getting Started

### Prerequisites
- Clarinet installed
- Node.js and npm

### Installation
```bash
git clone <repository>
cd QuotaX
npm install
```

### Testing
```bash
clarinet check
clarinet test
```

## Contract Structure

The QuotaX contract manages:
- Product quotas with limits and periods
- Importer allocations and usage
- Authority permissions
- Quota status and history

## Security

- Principal-based access control
- Admin-only administrative functions
- Validation checks on all transactions
- Immutable audit trail

## License

MIT License
