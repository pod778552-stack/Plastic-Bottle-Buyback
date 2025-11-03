# Plastic Bottle Buyback

A decentralized smart deposit-return system for plastic recycling with automated cryptocurrency payouts on the Stacks blockchain.

## Overview

The Plastic Bottle Buyback system provides an innovative solution to incentivize plastic recycling through blockchain technology. By integrating with reverse vending machines (RVMs), the system automatically verifies returned bottles and issues instant crypto payments to users, while tracking municipal recycling rates for environmental impact reporting.

## System Architecture

This project consists of two interconnected smart contracts:

### 1. Bottle Scanner Contract
- **Purpose**: Verification and validation of returned plastic bottles
- **Key Features**:
  - Bottle type identification (PET, HDPE, PP, etc.)
  - Weight measurement and validation
  - Condition assessment (intact, crushed, contaminated)
  - Integration with reverse vending machine sensors
  - Anti-fraud mechanisms to prevent duplicate scans
  - Batch processing capabilities for high-volume locations

### 2. Refund Issuer Contract
- **Purpose**: Payment processing and recycling analytics
- **Key Features**:
  - Instant cryptocurrency refund distribution
  - Variable deposit amounts based on bottle type and size
  - Municipal recycling rate tracking
  - Environmental impact metrics
  - User reward balances and withdrawal management
  - Real-time statistics aggregation

## How It Works

1. **Bottle Return**: User deposits plastic bottles into a reverse vending machine
2. **Verification**: The bottle-scanner contract validates each bottle's authenticity, type, and condition
3. **Approval**: Valid bottles are recorded on-chain with unique identifiers
4. **Payment**: The refund-issuer contract calculates deposit value and issues crypto payment
5. **Tracking**: Recycling statistics are updated for environmental reporting

## Technical Stack

- **Blockchain**: Stacks (Bitcoin L2)
- **Smart Contract Language**: Clarity
- **Development Framework**: Clarinet
- **Testing**: Vitest with Clarity integration

## Use Cases

- **Consumers**: Earn cryptocurrency by recycling plastic bottles
- **Municipalities**: Track recycling rates and meet environmental goals
- **Businesses**: Demonstrate corporate sustainability commitments
- **Environmental Organizations**: Access transparent recycling data

## Benefits

- **Transparency**: All transactions recorded immutably on blockchain
- **Instant Payments**: No waiting for vouchers or manual processing
- **Fraud Prevention**: Cryptographic verification prevents gaming the system
- **Data Insights**: Real-time recycling metrics for policy decisions
- **Scalability**: Support for multiple RVM locations and bottle types

## Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js v16 or higher
- Git

### Installation

```bash
# Clone the repository
git clone https://github.com/pod778552-stack/Plastic-Bottle-Buyback.git

# Navigate to project directory
cd Plastic-Bottle-Buyback

# Install dependencies
npm install

# Check contracts
clarinet check
```

### Testing

```bash
# Run all tests
npm test

# Run specific test file
npm test -- bottle-scanner.test.ts
```

## Contract Specifications

### Bottle Scanner

- Maintains a registry of verified bottles with unique hashes
- Validates bottle characteristics against predefined standards
- Prevents duplicate submissions within cooldown periods
- Supports multiple bottle categories with different criteria

### Refund Issuer

- Manages user balance accounts and withdrawal requests
- Calculates deposit values based on bottle type and market rates
- Aggregates recycling statistics by location and time period
- Provides admin functions for system parameter updates

## Environmental Impact

By making recycling financially rewarding and transparent, this system aims to:
- Increase plastic bottle recycling rates by 30-50%
- Reduce plastic pollution in landfills and oceans
- Provide verifiable data for environmental reporting
- Create economic incentives for sustainable behavior

## Security Considerations

- All contract functions include proper authorization checks
- Financial operations use safe arithmetic to prevent overflow
- User balances are protected with withdrawal limits
- Admin functions restricted to contract deployer

## Future Enhancements

- Mobile app integration for RVM location mapping
- NFT badges for top recyclers
- Integration with carbon credit markets
- Multi-material support (aluminum, glass)
- International currency support

## Contributing

Contributions are welcome! Please submit pull requests with:
- Clear description of changes
- Test coverage for new features
- Updated documentation

## License

MIT License - see LICENSE file for details

## Contact

For questions or support, please open an issue on GitHub.

---

**Building a sustainable future, one bottle at a time.** ♻️
