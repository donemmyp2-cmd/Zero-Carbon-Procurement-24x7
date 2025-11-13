# Zero-Carbon-Procurement-24x7

Contracting for round-the-clock clean energy time-matching.

## Overview

Zero-Carbon-Procurement-24x7 is a blockchain-based smart contract system designed to enable transparent and verifiable 24/7 clean energy procurement. This system ensures that energy consumption is matched with clean energy generation on an hourly basis, providing granular tracking and enforcement of sustainability goals.

## Purpose

The traditional approach to clean energy procurement often relies on annual or monthly averages, which can mask periods of fossil fuel usage. This system implements **time-matching**: ensuring that clean energy supply matches consumption hour-by-hour, location-by-location. This creates accountability for true zero-carbon operations.

## Architecture

The system consists of three core smart contracts:

### 1. Time-Matching Oracle (`time-matching-oracle.clar`)

This contract serves as the data oracle for hourly load verification and clean supply matching.

**Key Features:**
- Records hourly energy consumption by location
- Tracks clean energy supply with specific attributes (source type, location)
- Calculates matching scores between load and supply
- Provides timestamped verification data

**Use Cases:**
- Data centers proving hourly clean energy usage
- Industrial facilities tracking carbon-free operations
- Grid operators verifying renewable integration

### 2. Certificate Bridge (`cert-bridge.clar`)

This contract manages Energy Attribute Certificates (EACs) with granular tracking capabilities.

**Key Features:**
- Import certificates from external registries
- Retire certificates against specific consumption
- Generate cryptographic proofs of retirement
- Track certificate provenance and attributes

**Use Cases:**
- Converting traditional RECs to blockchain tokens
- Proving certificate ownership and retirement
- Cross-registry certificate bridging

### 3. SLO Enforcement (`slo-enforcement.clar`)

This contract enforces Service Level Objectives for clean energy coverage.

**Key Features:**
- Define percentage targets for hourly coverage (e.g., 90% clean)
- Monitor compliance in real-time
- Calculate and enforce financial penalties for deficits
- Generate compliance reports

**Use Cases:**
- Power Purchase Agreement (PPA) enforcement
- Corporate sustainability commitment tracking
- Regulatory compliance verification

## Technology Stack

- **Language:** Clarity (Stacks blockchain)
- **Development Framework:** Clarinet
- **Testing:** Vitest + Clarinet SDK
- **Blockchain:** Stacks (Bitcoin-anchored)

## Why Blockchain?

Blockchain technology provides several critical benefits for clean energy procurement:

1. **Immutability:** Historical data cannot be altered or disputed
2. **Transparency:** All stakeholders can verify claims independently
3. **Automation:** Smart contracts execute without intermediaries
4. **Composability:** Multiple parties can build on shared infrastructure

## Getting Started

### Prerequisites

- Clarinet installed ([Installation Guide](https://docs.hiro.so/clarinet))
- Node.js v16+ (for testing)
- Git

### Installation

```bash
git clone <repository-url>
cd Zero-Carbon-Procurement-24x7
npm install
```

### Development

Check contract syntax:
```bash
clarinet check
```

Run tests:
```bash
npm test
```

Deploy to testnet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

## Contract Interactions

### Recording Hourly Load
```clarity
(contract-call? .time-matching-oracle record-load location timestamp kwh-consumed)
```

### Importing Certificates
```clarity
(contract-call? .cert-bridge import-certificate certificate-id attributes amount)
```

### Setting SLO Targets
```clarity
(contract-call? .slo-enforcement set-target entity-id target-percentage penalty-rate)
```

## Project Structure

```
Zero-Carbon-Procurement-24x7/
├── contracts/
│   ├── time-matching-oracle.clar
│   ├── cert-bridge.clar
│   └── slo-enforcement.clar
├── tests/
│   └── [test files]
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml
├── package.json
└── README.md
```

## Contributing

Contributions are welcome! Please follow these steps:

1. Fork the repository
2. Create a feature branch
3. Commit your changes
4. Push to your branch
5. Open a Pull Request

## Security Considerations

- All contracts use read-only functions for data queries
- State changes require proper authorization
- Integer overflow protection built-in
- No cross-contract dependencies to minimize attack surface

## Future Enhancements

- Integration with IoT devices for automatic data submission
- Machine learning models for demand prediction
- Multi-chain bridge for broader certificate interoperability
- Mobile app for consumer tracking

## License

MIT License - See LICENSE file for details

## Contact

For questions, issues, or collaboration opportunities, please open an issue on GitHub.

---

**Building a 24/7 carbon-free future, one hour at a time.**
