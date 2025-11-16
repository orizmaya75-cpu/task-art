
## Overview

TaskArt is a decentralized platform built on Stacks blockchain that enables creators to submit work for on-chain bounties. Project owners post creative tasks with reward amounts, and contributors submit their work directly on-chain for review and payment.

## Core Features

### For Task Creators
- Post creative bounties with defined reward amounts
- Review submitted work from contributors
- Approve submissions and trigger automatic payments
- Cancel tasks and reclaim funds if no suitable submissions
- Track all submissions per task

### For Contributors
- Browse available bounties by category
- Submit work with metadata links (IPFS, Arweave, etc.)
- Receive instant payment upon approval
- Track submission status and history
- Build on-chain reputation

## How It Works

1. **Task Creation**: A creator posts a task with description, reward amount, and deadline
2. **Work Submission**: Contributors submit their work with metadata
3. **Review Process**: Creator reviews submissions and selects winner
4. **Payment**: Approved submission triggers automatic STX transfer to contributor
5. **Completion**: Task is marked complete and funds distributed

## Contract Functions

### Administrative
- `create-task`: Post new creative bounty
- `cancel-task`: Cancel task and reclaim funds
- `update-platform-fee`: Adjust platform commission

### Contributor Actions  
- `submit-work`: Submit creative work to a task
- `withdraw-rejected-submission`: Withdraw rejected work

### Review & Payment
- `approve-submission`: Accept work and pay contributor
- `reject-submission`: Decline submission

### Query Functions
- `get-task`: Retrieve task details
- `get-submission`: View submission information
- `get-task-submissions`: List all submissions for a task
- `get-user-submissions`: View contributor's submission history

## Technical Specifications

- **Contract Language**: Clarity
- **Blockchain**: Stacks
- **Payment Token**: STX
- **Storage**: On-chain metadata with external content references

## Project Structure

```
task-art/
├── contracts/
│   └── task-art.clar
├── tests/
│   └── task-art.test.ts
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── docs/
│   ├── pr-description.md
│   ├── pr-title.txt
│   └── commit-message.txt
├── Clarinet.toml
├── package.json
└── README.md
```

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Stacks wallet for testing

### Installation

```bash
# Clone repository
git clone <repository-url>
cd task-art

# Check contract syntax
clarinet check

# Run tests
clarinet test

# Start local development
clarinet integrate
```

## Usage Examples

### Creating a Task

```clarity
(contract-call? .task-art create-task 
  u1000000  ;; reward: 1 STX
  "Design a logo for DeFi protocol"
  "illustration"
  u144)  ;; deadline: ~1 day in blocks
```

### Submitting Work

```clarity
(contract-call? .task-art submit-work
  u1  ;; task-id
  "ipfs://QmX...abc123")  ;; content hash
```

### Approving Submission

```clarity
(contract-call? .task-art approve-submission
  u1)  ;; submission-id
```

## Security Considerations

- All funds are held in contract escrow
- Only task creator can approve submissions
- Contributors can only submit to active tasks
- Platform fee is capped at maximum threshold
- Reentrancy protection through status flags

## Platform Economics

- Platform fee: 2.5% of task rewards
- Minimum task reward: 100,000 micro-STX (0.1 STX)
- No submission fees for contributors
- Instant settlement on approval

## License

MIT License

## Support

For questions and support, please open an issue in the repository.
