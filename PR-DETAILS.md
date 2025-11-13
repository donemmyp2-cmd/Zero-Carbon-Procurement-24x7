# 24/7 Carbon-Free Energy Tracking System

## Overview

This PR introduces a complete blockchain-based system for tracking and enforcing 24/7 clean energy procurement. The system enables transparent, verifiable hour-by-hour matching of energy consumption with clean generation, moving beyond traditional annual or monthly averages.

## Problem Statement

Traditional clean energy procurement methods allow organizations to claim "100% renewable" status by purchasing enough certificates annually, even if they consume fossil fuel energy during off-peak renewable hours. This masks the true carbon impact of operations that run 24/7.

## Solution

Three interconnected smart contracts that work together to:
1. Track hourly energy loads and clean supply by location
2. Manage granular Energy Attribute Certificates (EACs)
3. Enforce service level objectives with automated penalties

## Contracts Implemented

### 1. **time-matching-oracle.clar** (297 lines)

**Purpose:** Oracle for hourly energy data verification

**Key Features:**
- Record hourly energy consumption by location (min 0.001 kWh, max 1M kWh)
- Track clean energy generation with source attributes (solar, wind, hydro, etc.)
- Calculate real-time matching scores between load and supply
- Location registry for approved reporting sites
- Authorized reporter system for data integrity
- Emergency pause mechanism

**Core Functions:**
- `record-load` - Log energy consumption with timestamp
- `record-supply` - Log clean energy generation
- `calculate-match` - Compute hourly matching percentage
- `verify-load` / `verify-supply` - Owner verification
- `get-oracle-status` - Query system state

**Data Structures:**
- Load data map: location + timestamp → consumption + verification
- Supply data map: location + timestamp + source → generation + carbon intensity
- Matching scores: location + timestamp → match % + deficit/surplus

---

### 2. **cert-bridge.clar** (331 lines)

**Purpose:** Bridge for importing and retiring Energy Attribute Certificates

**Key Features:**
- Import certificates from whitelisted external registries
- Track fractional ownership (1 MWh to 1M MWh per cert)
- Transfer certificates between parties
- Cryptographic retirement proofs using hash160
- Custom attributes for certificate metadata
- Registry whitelist for trusted sources

**Core Functions:**
- `import-certificate` - Bring EACs onto chain
- `transfer-certificate` - Trade certificate ownership
- `retire-certificate` - Permanently retire with proof hash
- `set-attribute` - Add metadata (vintage, fuel type, etc.)
- `get-bridge-stats` - Query total certs and retirements

**Data Structures:**
- Certificates map: ID → owner, amount, source, location, period
- Balances map: owner + ID → balance
- Retirements map: retirement ID → immutable proof record
- Attributes map: ID + key → value

---

### 3. **slo-enforcement.clar** (374 lines)

**Purpose:** Enforce compliance targets with automated financial penalties

**Key Features:**
- Set percentage targets for hourly clean coverage (50-100%)
- Record compliance periods with automatic violation detection
- Deposit-based penalty system
- Real-time penalty calculation
- Period finalization for accountability
- Multi-entity support

**Core Functions:**
- `set-target` - Define SLO (e.g., 90% hourly clean)
- `record-compliance` - Log period results, auto-detect violations
- `deposit-funds` / `withdraw-funds` - Manage penalty deposits
- `settle-penalty` - Execute penalty from deposit
- `calculate-penalty` - Preview potential costs

**Data Structures:**
- SLO targets: entity → target %, penalty rate, timestamps
- Compliance records: entity + period → load, supply, match %
- Violations: entity + period → deficit, penalty, paid status
- Deposits: entity → STX balance for penalties

## Technical Implementation

### Clarity Best Practices Applied
- ✅ No cross-contract calls (per requirements)
- ✅ No trait usage (standalone contracts)
- ✅ Read-only functions for safe queries
- ✅ Authorization checks on state changes
- ✅ Integer overflow protection via constants
- ✅ Proper error handling with distinct error codes
- ✅ Emergency pause mechanisms

### Security Features
- Owner-only administrative functions
- Authorized reporter/importer/auditor patterns
- Duplicate prevention (no double-reporting)
- Balance/supply validation ranges
- Immutable retirement records

### Data Integrity
- Stacks block height timestamping
- Cryptographic proof hashes (hash160)
- Verifiable audit trails
- Location registration system

## Use Cases

**Enterprise:**
- Data centers proving 24/7 clean operations
- Manufacturing facilities tracking carbon-free hours
- Crypto miners demonstrating green energy usage

**Utilities:**
- Grid operators verifying renewable integration
- Power purchase agreement (PPA) enforcement
- Real-time carbon intensity tracking

**Compliance:**
- Regulatory reporting with immutable records
- Corporate sustainability commitments (RE100, etc.)
- Carbon accounting for ESG metrics

## Testing

All contracts pass `clarinet check` with 42 warnings (unchecked data - expected for external inputs).

**To Run Tests:**
```bash
npm install
npm test
```

## Configuration

**Clarinet.toml** includes all three contracts:
- `time-matching-oracle`
- `cert-bridge`
- `slo-enforcement`

**Settings:** Devnet, Testnet, Mainnet configs included

## Future Enhancements

1. **Cross-Contract Integration:** Oracle feeding data to SLO enforcement
2. **Aggregation Functions:** Multi-location rollups
3. **Historical Queries:** Time-series data retrieval
4. **Certificate Marketplace:** Peer-to-peer trading
5. **IoT Integration:** Automatic meter data submission
6. **Machine Learning:** Demand prediction for proactive procurement

## Breaking Changes

None - this is initial implementation

## Migration Guide

N/A - greenfield deployment

## Documentation Updates

- README.md: Comprehensive system overview
- Contract comments: Inline documentation
- Function descriptions: Clear parameter explanations

## Checklist

- [x] All contracts compile (`clarinet check` passes)
- [x] No cross-contract calls
- [x] No trait usage
- [x] 150+ lines per contract (297, 331, 374 lines)
- [x] Clean Clarity syntax
- [x] Proper data types throughout
- [x] Authorization checks implemented
- [x] Emergency controls in place
- [x] README.md created
- [x] PR-DETAILS.md created

## Deployment Considerations

### Gas Costs
- Read operations: Minimal (read-only functions)
- Write operations: Moderate (map inserts ~5000 µSTX)
- Complex calculations: Higher (matching score computation)

### Storage Requirements
- Each load record: ~200 bytes
- Each certificate: ~500 bytes  
- Each violation: ~300 bytes

### Scalability
- Designed for millions of records
- Map-based storage (O(1) lookups)
- No iteration required for queries

## License

MIT License

## Questions?

Open an issue or contact via GitHub.

---

**Building verifiable 24/7 carbon-free energy, one block at a time.**
