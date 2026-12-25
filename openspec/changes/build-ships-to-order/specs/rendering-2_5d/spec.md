## MODIFIED Requirements

### Requirement: Port and shipyard animate while operational

An operational port SHALL loop its facing's six operational frames at 0.45 s each: its crane lifts a crate off the wharf, swings it onto the quay, sets it down and swings back out. An operational shipyard with a ship on order SHALL loop its facing's five operational frames, from keel to empty slipway. Without an order it SHALL show the empty slipway, frame 4, and stand still, also with Reduce Motion on. An entry MAY give each frame its own duration, exactly one positive duration per frame.

#### Scenario: Cargo comes ashore at an operational port

- **WHEN** the renderer draws an operational port facing east
- **THEN** it loops `building-port-e-operational-0` to `-5`, at 0.45 s each, 2.7 s per pass

#### Scenario: The shipyard planks a hull and launches it

- **WHEN** the renderer draws an operational shipyard facing north with a ship on order
- **THEN** it loops `building-shipyard-n-operational-0` to `-4`
- **AND** frames 0–2, keel and ribs, then two and four strakes, show for 2.5 s each
- **AND** the finished hull with six strakes, frame 3, shows the longest, 4 s
- **AND** the empty slipway, frame 4, shows the shortest, 1.25 s
- **AND** one pass lasts 12.75 s

#### Scenario: A shipyard without an order rests

- **WHEN** a shipyard facing north launches its ship and has no further order
- **THEN** it shows `building-shipyard-n-operational-4` without moving, until a ship is ordered
