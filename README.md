# Calendar Chunking Reality Distorter

A Clarity smart contract system that converts 30-minute time blocks into a performance art piece about optimism, modeling the multiplicative nature of meetings and the dissolution of focus time.

## Overview

The Calendar Chunking Reality Distorter is a blockchain-based time management analysis system that tracks and models common workplace phenomena: meeting multiplication and focus time evaporation. Built on the Stacks blockchain using Clarity, this project provides transparent, immutable records of how time commitments evolve in organizational settings.

## Contracts

### meeting-multiplication-matrix

Models how one sync produces three follow-ups and a postmortem. This contract tracks meeting chains, calculates multiplication factors, and provides insights into how initial meetings spawn subsequent gatherings.

**Key Features:**
- Track parent meetings and their spawned follow-ups
- Calculate meeting multiplication rates
- Store meeting metadata (duration, participants, outcomes)
- Query meeting chains and their total time cost

### focus-time-evaporation-engine

Predicts how deep work dissolves upon Slack activity. This contract monitors focus time blocks and models the impact of interruptions on productivity.

**Key Features:**
- Register focus time blocks with duration and protection levels
- Track interruption events and their sources
- Calculate evaporation rates based on interruption patterns
- Provide analytics on focus time sustainability

## Technical Stack

- **Language:** Clarity
- **Platform:** Stacks Blockchain
- **Development Tool:** Clarinet
- **Testing Framework:** Vitest

## Architecture

The system consists of two independent contracts that operate on complementary aspects of time management:

1. **meeting-multiplication-matrix**: Focuses on the exponential growth of synchronous communication
2. **focus-time-evaporation-engine**: Analyzes the decay of dedicated work time under interruption

Both contracts maintain their own state and can be queried independently, providing a comprehensive view of organizational time dynamics.

## Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js and npm (for testing)
- Stacks wallet for deployment

### Installation

```bash
git clone <repository-url>
cd Calendar-Chunking-Reality-Distorter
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

### Deployment

Deploy to Stacks testnet:
```bash
clarinet deploy --testnet
```

## Usage Examples

### Meeting Multiplication Matrix

```clarity
;; Register a parent meeting
(contract-call? .meeting-multiplication-matrix create-meeting 
  "Weekly Sync" 
  u30 
  u5)

;; Record a follow-up meeting
(contract-call? .meeting-multiplication-matrix spawn-followup 
  u0 
  "Action Items Review" 
  u30)
```

### Focus Time Evaporation Engine

```clarity
;; Register a focus block
(contract-call? .focus-time-evaporation-engine register-focus-block 
  u120 
  "Deep Work")

;; Log an interruption
(contract-call? .focus-time-evaporation-engine record-interruption 
  u0 
  "slack" 
  u5)
```

## Data Models

### Meeting Entity
- Meeting ID
- Title
- Duration (minutes)
- Participant count
- Parent meeting reference
- Spawn count
- Creator address
- Timestamp

### Focus Block Entity
- Block ID
- Duration (minutes)
- Protection level
- Interruption count
- Remaining focus time
- Owner address
- Start time

## Smart Contract Functions

Both contracts expose read-only and public functions for interaction:

**Read-Only Functions:**
- Data retrieval
- Statistical calculations
- Chain analysis

**Public Functions:**
- Entity creation
- State updates
- Event recording

## Testing

The project includes comprehensive test suites for both contracts:

```bash
npm test
```

Tests cover:
- Contract initialization
- Function execution
- State transitions
- Error handling
- Edge cases

## License

MIT License

## Contributing

Contributions welcome! Please submit pull requests with:
- Clear descriptions
- Test coverage
- Documentation updates

## Acknowledgments

Built as a commentary on modern workplace time management challenges, highlighting the tension between collaborative work and focused individual contribution.
