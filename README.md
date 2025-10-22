# CommunityFridge-FoodShare

A blockchain-based community refrigerator network for food sharing with safety protocols, donation tracking, and waste reduction initiatives.

## Overview

CommunityFridge-FoodShare is a decentralized platform built on the Stacks blockchain that enables communities to establish and manage shared refrigerators for food distribution. The system incorporates safety protocols, real-time monitoring, donation tracking, and incentive mechanisms to reduce food waste while ensuring food safety and community engagement.

## Problem Statement

Food insecurity affects millions while simultaneously, tons of edible food go to waste daily. Community fridges bridge this gap, but traditional implementations face challenges:

- Lack of transparency in food safety monitoring
- Difficulty tracking donations and distribution
- No incentive system for contributors
- Limited visibility of fridge locations and capacity
- Absence of standardized safety protocols

## Solution

CommunityFridge-FoodShare leverages blockchain technology to create a transparent, efficient, and safe community food sharing network with four core components:

### 1. Fridge Location Registry
Maps community fridges with real-time capacity monitoring, temperature tracking, and operating hours to help users find available resources.

### 2. Food Safety Protocol
Tracks expiration dates, monitors temperature violations, and coordinates health compliance inspections to ensure food safety standards.

### 3. Donation Tracking System
Records all food donations, tracks distribution metrics, and identifies high-need areas to optimize resource allocation.

### 4. Contributor Reward Tokens
Incentivizes food donors, fridge hosts, and volunteers maintaining safety standards through a token-based reward system.

## Key Features

- **Decentralized Registry**: Transparent mapping of all community fridge locations
- **Safety First**: Automated temperature monitoring and expiration tracking
- **Incentive Mechanism**: Token rewards for contributors and volunteers
- **Data-Driven Insights**: Analytics on donation patterns and high-need areas
- **Community Governance**: Decentralized decision-making for network expansion
- **Compliance Tracking**: Health inspection coordination and violation reporting

## Smart Contracts

The platform consists of four interconnected Clarity smart contracts:

1. **fridge-location-registry.clar** - Manages fridge locations and monitoring data
2. **food-safety-protocol.clar** - Enforces safety standards and compliance
3. **donation-tracking-system.clar** - Records donations and distribution
4. **contributor-reward-tokens.clar** - Manages incentive distribution

## Technology Stack

- **Blockchain**: Stacks (Bitcoin Layer)
- **Smart Contracts**: Clarity
- **Development Framework**: Clarinet
- **Testing**: Clarinet Test Framework

## Getting Started

### Prerequisites

- Clarinet installed ([Installation Guide](https://docs.hiro.so/clarinet/installation))
- Stacks Wallet for interaction
- Node.js (for testing)

### Installation

```bash
# Clone the repository
git clone https://github.com/mahmudabdullahi10200-gif/CommunityFridge-FoodShare.git

# Navigate to project directory
cd CommunityFridge-FoodShare

# Check contracts
clarinet check

# Run tests
clarinet test
```

### Contract Deployment

```bash
# Deploy to testnet
clarinet deploy --testnet

# Deploy to mainnet
clarinet deploy --mainnet
```

## Usage Examples

### Register a Community Fridge
```clarity
(contract-call? .fridge-location-registry register-fridge
    "Downtown Community Center"
    "123 Main St"
    u100
    u4
)
```

### Record a Food Donation
```clarity
(contract-call? .donation-tracking-system record-donation
    u1
    "Fresh vegetables"
    u50
    u1735804800
)
```

### Report Temperature Violation
```clarity
(contract-call? .food-safety-protocol report-temperature-violation
    u1
    u10
)
```

### Claim Contributor Rewards
```clarity
(contract-call? .contributor-reward-tokens claim-rewards)
```

## Impact Metrics

The platform tracks:
- Total food donated (pounds/kg)
- Number of active community fridges
- Temperature compliance rates
- Distribution patterns and high-need areas
- Contributor participation levels

## Community Governance

Token holders can participate in governance decisions including:
- New fridge location approvals
- Safety protocol updates
- Reward distribution adjustments
- Network expansion proposals

## Security Considerations

- All temperature data is immutable on-chain
- Multi-signature requirements for critical operations
- Time-locked administrative functions
- Transparent audit trails for all transactions

## Contributing

We welcome contributions from the community! Please read our contributing guidelines before submitting pull requests.

## Roadmap

- **Phase 1**: Core contract deployment and testing
- **Phase 2**: Mobile app integration for real-time monitoring
- **Phase 3**: IoT sensor integration for automated reporting
- **Phase 4**: Cross-chain bridge for broader ecosystem integration

## License

MIT License - see LICENSE file for details

## Support

For questions, issues, or suggestions:
- Open an issue on GitHub
- Join our community Discord
- Email: support@communityfridge-foodshare.org

## Acknowledgments

Built with support from the Stacks community and food security advocates worldwide.

---

**Together, we can eliminate food waste and food insecurity, one community fridge at a time.**
