# Smart Contract Public Bicycle and Scooter Sharing Programs

A comprehensive Clarity smart contract system for managing public bicycle and scooter sharing programs with safety compliance, regulatory oversight, and user education components.

## System Overview

This system consists of five interconnected smart contracts that manage different aspects of shared mobility:

1. **Bike Share Management** - Coordinates bicycle rental systems and station locations
2. **Electric Scooter Regulation** - Manages permits for e-scooter companies and usage rules
3. **Safety Equipment Compliance** - Ensures shared vehicles meet safety standards
4. **Parking and Storage Coordination** - Manages designated parking areas
5. **User Safety Education** - Coordinates helmet distribution and safety programs

## Contract Architecture

Each contract operates independently with no cross-contract calls, ensuring modularity and reduced complexity. The system uses role-based access control with owners, operators, and users having different permission levels.

## Key Features

- Real-time vehicle tracking and availability
- Automated permit management and renewal
- Safety equipment compliance monitoring
- Dynamic parking area management
- User education program coordination
- Comprehensive audit trails

## Getting Started

1. Install dependencies:
   \`\`\`bash
   npm install
   \`\`\`

2. Run tests:
   \`\`\`bash
   npm test
   \`\`\`

3. Deploy contracts:
   \`\`\`bash
   clarinet deploy
   \`\`\`

## Testing

The system includes comprehensive test coverage using Vitest with over 135 test cases covering all contract functions, error conditions, and edge cases.

## Security

All contracts implement proper authorization checks, input validation, and error handling to ensure secure operation in production environments.
