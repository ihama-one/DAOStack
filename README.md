# DAOStack

A comprehensive DAO governance protocol for the Stacks blockchain enabling protocol upgrades, treasury fund management, and parameter adjustments through multi-stage voting and timelock execution.

## Overview

DAOStack is a fully-featured decentralized autonomous organization (DAO) governance system built with Clarity smart contracts. It implements a robust voting mechanism with built-in security features including quorum requirements, approval thresholds, timelock execution, and multi-stage proposal lifecycles.

## Features

### Core Governance Features
- **Multi-Type Proposals**: Support for three proposal types:
  - Treasury proposals for fund allocation
  - Parameter proposals for governance adjustments
  - Protocol upgrade proposals for contract migrations
- **Voting Power Management**: Token-based voting system with delegation capabilities
- **Quorum and Approval Thresholds**: Configurable requirements for proposal passage
- **Timelock Execution**: Built-in delay between proposal approval and execution for security
- **Proposal Lifecycle Management**: Complete workflow from creation to execution or cancellation

### Security Features
- **Multi-Stage Voting**: Proposals must pass voting, queue, and timelock stages before execution
- **Emergency Pause**: Contract owner can pause operations in emergencies
- **Proposal Expiration**: Automatic expiration of stale proposals
- **Vote Tracking**: Prevention of double voting and transparent vote records
- **Authorization Checks**: Role-based access control throughout the contract

### Treasury Management
- **Deposit System**: Anyone can contribute funds to the treasury
- **Controlled Withdrawals**: Treasury funds only accessible through approved proposals
- **Transaction Logging**: Complete audit trail of treasury operations
- **Balance Tracking**: Real-time treasury balance visibility

## Technical Specifications

### Blockchain Details
- **Blockchain**: Stacks
- **Language**: Clarity (Version 3)
- **Contract Name**: DAOStack
- **Version**: 1.0.0

### Governance Parameters

| Parameter | Default Value | Description |
|-----------|---------------|-------------|
| Proposal Duration | 1440 blocks (~10 days) | Length of voting period |
| Timelock Duration | 144 blocks (~1 day) | Delay before execution |
| Quorum Threshold | 20% | Minimum participation required |
| Approval Threshold | 51% | Minimum votes for passage |
| Min Proposal Threshold | 1000 tokens | Minimum voting power to create proposals |
| Proposal Expiration | 4320 blocks (~30 days) | Time after timelock to execute |

### Error Codes

| Code | Error | Description |
|------|-------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Insufficient permissions or voting power |
| u101 | ERR-PROPOSAL-NOT-FOUND | Invalid proposal ID or cancelled proposal |
| u102 | ERR-ALREADY-VOTED | User has already voted on this proposal |
| u103 | ERR-VOTING-ENDED | Voting period has concluded |
| u104 | ERR-VOTING-NOT-ENDED | Voting period still active |
| u105 | ERR-PROPOSAL-FAILED | Proposal did not meet thresholds |
| u106 | ERR-TIMELOCK-NOT-EXPIRED | Timelock period not yet complete |
| u107 | ERR-ALREADY-EXECUTED | Proposal has already been executed |
| u108 | ERR-INVALID-PROPOSAL | Invalid proposal parameters |
| u109 | ERR-INSUFFICIENT-BALANCE | Insufficient treasury or voting balance |
| u110 | ERR-INVALID-PARAMETER | Invalid parameter name or value |
| u111 | ERR-PROPOSAL-EXPIRED | Proposal exceeded expiration window |

## Installation

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) (v2.0 or higher)
- [Node.js](https://nodejs.org/) (v16 or higher)
- Stacks wallet for deployment

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd DAOStack
```

2. Install dependencies:
```bash
cd DAOStack_contract
npm install
```

3. Check contract syntax:
```bash
clarinet check
```

4. Run tests:
```bash
clarinet test
```

## Usage Examples

### Creating a Treasury Proposal

```clarity
(contract-call? .DAOStack create-proposal
    u1  ;; PROPOSAL-TYPE-TREASURY
    "Fund Development Team"
    "Allocate 100,000 STX for Q1 2024 development work"
    (some 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)  ;; recipient
    u100000000000  ;; amount in microSTX (100,000 STX)
    ""  ;; parameter-name (not used for treasury)
    u0  ;; parameter-value (not used for treasury)
)
```

### Creating a Parameter Proposal

```clarity
(contract-call? .DAOStack create-proposal
    u2  ;; PROPOSAL-TYPE-PARAMETER
    "Increase Voting Period"
    "Extend voting period from 10 days to 14 days"
    none  ;; target (not used for parameters)
    u0  ;; amount (not used for parameters)
    "voting-period"
    u2016  ;; new value (~14 days)
)
```

### Voting on a Proposal

```clarity
(contract-call? .DAOStack vote
    u1  ;; proposal-id
    true  ;; vote-for (true = yes, false = no)
)
```

### Delegating Voting Power

```clarity
(contract-call? .DAOStack delegate-voting-power
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7  ;; delegate to
    u5000  ;; amount of voting power
)
```

### Queuing a Proposal (After Voting Ends)

```clarity
(contract-call? .DAOStack queue-proposal u1)
```

### Executing a Proposal (After Timelock)

```clarity
(contract-call? .DAOStack execute-proposal u1)
```

### Depositing to Treasury

```clarity
(contract-call? .DAOStack deposit-treasury u50000000000)  ;; 50,000 STX
```

## Contract Functions Documentation

### Public Functions

#### Administrative Functions

**set-voting-power**
```clarity
(set-voting-power (account principal) (power uint))
```
Sets voting power for an account. Only callable by contract owner.

**pause-contract**
```clarity
(pause-contract (paused bool))
```
Pauses or unpauses contract operations. Only callable by contract owner.

#### Governance Functions

**create-proposal**
```clarity
(create-proposal
    (proposal-type uint)
    (title (string-ascii 100))
    (description (string-ascii 500))
    (target (optional principal))
    (amount uint)
    (parameter-name (string-ascii 50))
    (parameter-value uint))
```
Creates a new governance proposal. Requires minimum voting power threshold.

**vote**
```clarity
(vote (proposal-id uint) (vote-for bool))
```
Cast a vote on an active proposal. Each address can vote once per proposal.

**queue-proposal**
```clarity
(queue-proposal (proposal-id uint))
```
Queues a passed proposal for execution after timelock. Validates quorum and approval thresholds.

**execute-proposal**
```clarity
(execute-proposal (proposal-id uint))
```
Executes a queued proposal after timelock expires. Performs proposal-specific actions.

**cancel-proposal**
```clarity
(cancel-proposal (proposal-id uint))
```
Cancels a proposal. Only callable by proposer or contract owner.

**delegate-voting-power**
```clarity
(delegate-voting-power (to principal) (amount uint))
```
Delegates voting power to another address.

#### Treasury Functions

**deposit-treasury**
```clarity
(deposit-treasury (amount uint))
```
Deposits STX tokens to the DAO treasury.

### Read-Only Functions

**get-proposal**
```clarity
(get-proposal (proposal-id uint))
```
Returns complete proposal information including votes and status.

**get-vote**
```clarity
(get-vote (proposal-id uint) (voter principal))
```
Returns voting record for a specific voter on a proposal.

**has-user-voted**
```clarity
(has-user-voted (proposal-id uint) (voter principal))
```
Checks if a user has voted on a proposal.

**get-voting-power**
```clarity
(get-voting-power (account principal))
```
Returns voting power for an account.

**get-proposal-count**
```clarity
(get-proposal-count)
```
Returns total number of proposals created.

**get-treasury-balance**
```clarity
(get-treasury-balance)
```
Returns current treasury balance in microSTX.

**get-total-voting-power**
```clarity
(get-total-voting-power)
```
Returns total voting power in circulation.

**get-governance-parameters**
```clarity
(get-governance-parameters)
```
Returns all current governance parameters.

**is-proposal-passed**
```clarity
(is-proposal-passed (proposal-id uint))
```
Checks if a proposal has met quorum and approval thresholds.

**can-execute-proposal**
```clarity
(can-execute-proposal (proposal-id uint))
```
Checks if a proposal is ready for execution.

## Deployment Guide

### Local Deployment (Devnet)

1. Start Clarinet console:
```bash
clarinet console
```

2. Deploy the contract:
```clarity
(contract-call? .DAOStack set-voting-power tx-sender u10000)
```

### Testnet Deployment

1. Configure testnet settings in `settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments apply -p testnet
```

3. Initialize voting power for initial stakeholders:
```bash
clarinet deployments run --testnet
```

### Mainnet Deployment

1. Audit the contract thoroughly
2. Configure mainnet settings in `settings/Mainnet.toml`
3. Test all functionality on testnet
4. Deploy to mainnet:
```bash
clarinet deployments apply -p mainnet
```

### Post-Deployment Setup

1. Set voting power for initial token holders
2. Deposit initial treasury funds
3. Create first governance proposal for parameter finalization
4. Establish governance procedures and documentation
5. Transfer contract ownership if needed

## Proposal Lifecycle

```
1. CREATION
   - User with sufficient voting power creates proposal
   - Proposal enters active voting period

2. VOTING PERIOD (1440 blocks / ~10 days)
   - Token holders cast votes
   - Votes weighted by voting power
   - Each address votes once

3. VOTING ENDS
   - Anyone can call queue-proposal
   - System checks quorum (20%) and approval (51%)
   - If passed, proposal enters timelock

4. TIMELOCK PERIOD (144 blocks / ~1 day)
   - Waiting period for security
   - Community can review before execution

5. EXECUTION WINDOW (4320 blocks / ~30 days)
   - Anyone can call execute-proposal
   - Proposal-specific action performed
   - After window, proposal expires
```

## Security Considerations

### Best Practices

1. **Voting Power Distribution**: Ensure initial voting power is distributed fairly to prevent centralization
2. **Proposal Review**: Thoroughly review all proposals before voting, especially treasury and upgrade proposals
3. **Timelock Importance**: Use the timelock period to identify and cancel malicious proposals
4. **Parameter Changes**: Be cautious when voting on parameter changes that affect quorum or approval thresholds
5. **Treasury Management**: Implement multi-signature or additional safeguards for large treasury operations

### Known Limitations

1. **Voting Power Management**: Initial voting power must be set by contract owner
2. **Upgrade Mechanism**: Protocol upgrades require manual contract migration
3. **Vote Delegation**: Delegated voting power cannot be recalled during active votes
4. **Fixed Thresholds**: Quorum and approval thresholds are constants and require parameter proposals to change

### Security Features

- **Timelock Protection**: Mandatory delay prevents immediate execution of approved proposals
- **Proposal Expiration**: Prevents indefinite execution windows
- **Emergency Pause**: Contract owner can halt operations if vulnerabilities are discovered
- **Vote Tracking**: Immutable record of all votes prevents manipulation
- **Authorization Layers**: Multiple checks throughout execution flow

## Testing

### Running Tests

```bash
cd DAOStack_contract
clarinet test
```

### Test Coverage Areas

- Proposal creation validation
- Voting mechanics and restrictions
- Quorum and approval calculations
- Timelock enforcement
- Treasury operations
- Parameter updates
- Authorization checks
- Edge cases and error conditions

## Contributing

Contributions are welcome. Please ensure:

1. All tests pass before submitting pull requests
2. New features include comprehensive tests
3. Code follows Clarity best practices
4. Documentation is updated for new features

## License

This project is provided as-is for educational and development purposes. Please conduct thorough security audits before deploying to mainnet.

## Support and Resources

- **Clarity Documentation**: https://docs.stacks.co/clarity
- **Clarinet Documentation**: https://docs.hiro.so/clarinet
- **Stacks Blockchain**: https://www.stacks.co/

## Version History

**1.0.0** - Initial release
- Multi-type proposal system
- Voting and delegation mechanisms
- Treasury management
- Timelock execution
- Emergency pause functionality
