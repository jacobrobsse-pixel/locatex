LocateX is a decentralized emergency locator system built on the Stacks blockchain using Clarity smart contracts. The system enables verified emergency reporting, rescue coordinate management, and trusted responder networks for life-critical situations.

## Core Features

### Emergency Reporting
- Submit emergency situations with GPS coordinates
- Include emergency type classification (medical, fire, accident, etc.)
- Timestamp verification for incident tracking
- Reporter identity verification

### Rescue Coordination
- Verified responder registration system
- Coordinate verification and validation
- Emergency status tracking and updates
- Response time logging

### Trust Network
- Reputation system for responders
- Emergency report validation
- False report penalty system
- Community verification mechanisms

## Smart Contract Architecture

### Main Contract: emergency-locator.clar
The primary contract managing all emergency locator functionality including:
- Emergency report submissions
- Responder registration and verification
- Coordinate validation systems
- Status tracking and updates

## Key Data Structures

### Emergency Report
```clarity
{
  id: uint,
  reporter: principal,
  latitude: int,
  longitude: int,
  emergency-type: (string-ascii 50),
  description: (string-ascii 500),
  timestamp: uint,
  status: (string-ascii 20),
  responder: (optional principal),
  verified: bool
}
```

### Responder Profile
```clarity
{
  principal: principal,
  name: (string-ascii 100),
  certification: (string-ascii 100),
  reputation-score: uint,
  total-responses: uint,
  verified: bool,
  active: bool
}
```

## Contract Functions

### Public Functions
- `submit-emergency`: Report new emergency with coordinates
- `register-responder`: Register as certified emergency responder
- `accept-emergency`: Responder accepts emergency assignment
- `update-emergency-status`: Update emergency response status
- `verify-coordinates`: Validate reported coordinates
- `complete-emergency`: Mark emergency as resolved

### Read-Only Functions
- `get-emergency`: Retrieve emergency details by ID
- `get-responder`: Get responder information
- `get-active-emergencies`: List all active emergencies
- `get-emergency-count`: Total number of emergencies reported

## Security Features

- Principal-based authentication
- Coordinate validation bounds checking
- Emergency status verification
- Responder certification requirements
- Anti-spam mechanisms
- False report detection

## Usage Examples

### Reporting an Emergency
```clarity
(contract-call? .emergency-locator submit-emergency 
  40.7128 -74.0060 "medical" 
  "Heart attack victim needs immediate assistance")
```

### Registering as Responder
```clarity
(contract-call? .emergency-locator register-responder 
  "John Smith" "EMT Certified" "Emergency Medical Technician")
```

## Testing

Run the test suite with:
```bash
clarinet test
```

Verify contract syntax:
```bash
clarinet check
```

## Deployment

Deploy to testnet:
```bash
clarinet deploy --testnet
```

## Contributing

1. Fork the repository
2. Create feature branch
3. Add comprehensive tests
4. Ensure `clarinet check` passes
5. Submit pull request

## License

MIT License - see LICENSE file for details

## Emergency Disclaimer

This system is designed to supplement, not replace, official emergency services. Always contact local emergency services (911, etc.) for immediate life-threatening situations.

## Support

For technical support and feature requests, please open an issue in the project repository.