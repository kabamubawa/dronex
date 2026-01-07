## Overview

DroneX is a blockchain-based drone delivery coordination system built on Stacks using Clarity smart contracts. It provides a decentralized air logistics routing platform that manages drone operators, delivery routes, packages, and coordination zones.

## Features

- **Drone Operator Registration**: Register and manage drone operators with certification levels
- **Delivery Route Management**: Create, claim, and complete delivery routes with real-time tracking
- **Package Tracking**: Full lifecycle tracking of packages from registration to delivery
- **Coordination Zones**: Define and manage airspace zones with capacity limits
- **Route Scheduling**: Time-based scheduling with conflict detection
- **Payment System**: Automated payment handling with deposits and fee distribution
- **Reputation System**: Track operator performance and delivery success rates
- **Emergency Protocols**: Handle emergency situations and route cancellations

## Core Functionality

### Operator Management
- Register drone operators with certification details
- Track operator reputation and delivery statistics
- Manage operator status (active/suspended)
- Handle security deposits

### Route Coordination
- Create delivery routes with waypoints and time windows
- Claim routes by qualified operators
- Complete routes with proof of delivery
- Cancel routes with refund logic

### Package Handling
- Register packages with sender/recipient details
- Assign packages to routes
- Track package status through delivery lifecycle
- Mark packages as delivered

### Zone Management
- Define coordination zones with GPS boundaries
- Set capacity limits per zone
- Monitor zone utilization in real-time
- Prevent airspace conflicts

## Smart Contract Structure

### Data Maps
- `operators`: Drone operator registry
- `routes`: Delivery route definitions
- `packages`: Package tracking information
- `zones`: Coordination zone configurations
- `zone-usage`: Real-time zone capacity tracking
- `operator-stats`: Performance metrics per operator

### Public Functions
- `register-operator`: Register new drone operator
- `create-route`: Create new delivery route
- `claim-route`: Operator claims available route
- `complete-route`: Mark route as completed
- `cancel-route`: Cancel route with refunds
- `register-package`: Register package for delivery
- `assign-package-to-route`: Link package to route
- `mark-delivered`: Complete package delivery
- `create-zone`: Define new coordination zone
- `emergency-land`: Trigger emergency protocol
- `update-operator-status`: Admin function to manage operators

### Read-Only Functions
- `get-operator`: Retrieve operator details
- `get-route`: Get route information
- `get-package`: Check package status
- `get-zone`: View zone configuration
- `get-zone-capacity`: Check available zone capacity
- `get-operator-stats`: View operator performance
- `is-route-available`: Check route availability
- `can-operator-claim`: Verify operator eligibility

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm
- Basic understanding of Clarity and Stacks blockchain

### Installation

```bash
cd dronex
npm install
```

### Running Tests

```bash
clarinet test
```

### Checking Contract Syntax

```bash
clarinet check
```

### Deployment

```bash
clarinet deploy
```

## Usage Example

### Register as Operator
```clarity
(contract-call? .drone-coordination register-operator 
  u3 
  "Class-A-Cert-12345" 
  u10000)
```

### Create Delivery Route
```clarity
(contract-call? .drone-coordination create-route 
  {lat: u37774900, lon: u-122419400}  ;; Start: San Francisco
  {lat: u37871593, lon: u-122258526}  ;; End: Oakland
  u1000000  ;; Reward: 1 STX
  u1000     ;; Start time
  u2000     ;; End time
  u1)       ;; Zone ID
```

### Register Package
```clarity
(contract-call? .drone-coordination register-package 
  u5000     ;; Weight: 5kg
  u100      ;; Value: 100 STX
  'SP2RECIPIENT...)
```

## Security Considerations

- All operators must provide security deposits
- Route claims are locked to prevent double-claiming
- Emergency protocols can override normal operations
- Admin functions are protected by contract owner checks
- Zone capacity enforced to prevent airspace congestion

## Contract Constants

- `contract-owner`: Deployer address
- `min-operator-deposit`: 1000 µSTX
- `route-creation-fee`: 100 µSTX
- `package-fee`: 10 µSTX
- Various error codes for validation

## Error Codes

- `err-owner-only`: Unauthorized admin action
- `err-not-found`: Resource not found
- `err-unauthorized`: Insufficient permissions
- `err-already-exists`: Duplicate registration
- `err-invalid-status`: Invalid state transition
- `err-insufficient-deposit`: Deposit below minimum
- `err-zone-full`: Zone at capacity
- `err-time-conflict`: Scheduling conflict
- `err-invalid-certification`: Operator not qualified

## Contributing

This is a demonstration project for decentralized drone coordination. Contributions and improvements are welcome.

## License

MIT License

## Contact

For questions and support, please open an issue in the repository.
