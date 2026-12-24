## MODIFIED Requirements

### Requirement: Input command queue
Player inputs (place building, demolish, etc.) SHALL be expressed as `Command` values queued for the next tick boundary. Commands MUST NOT be applied mid-tick. Between two ticks they SHALL be applied only on request (see "Queued commands apply on request").

#### Scenario: Command applied at next tick
- **WHEN** a command is enqueued during tick T
- **THEN** the command's effects are observable starting at tick T+1

## ADDED Requirements

### Requirement: Queued commands apply on request
While no tick runs, the world SHALL apply its queued commands on request, in order and with the checks a tick makes, and return their events. The tick count, the simulated time and every system SHALL stay as they are, and the queue SHALL be empty afterwards. Trades applied this way SHALL count in the season's statistics and toward goals.

#### Scenario: Queued commands apply without a tick
- **WHEN** a house is enqueued and the queue is applied on request
- **THEN** the house stands as a building site, its price is deducted, the returned events hold `buildingPlaced`, and the tick count and simulated time are unchanged

#### Scenario: Applying early gives the same world
- **WHEN** two equal worlds get the same place and demolish commands, one applies its queue on request before the next tick, and both then run 100 ticks
- **THEN** the two worlds are byte-identical when Codable-encoded

#### Scenario: A trade applied early is booked
- **WHEN** the player sells wood at the market and the queue is applied on request
- **THEN** the season's statistics and the trade goal's count include the sale

#### Scenario: A game that is over refuses commands on request
- **WHEN** the game is over, a house is enqueued and the queue is applied on request
- **THEN** no house is placed and the queue is empty
