## ADDED Requirements

### Requirement: A port cut off from the town reports it
An operational port of the player's SHALL report no route to storage when it has a road, its island holds an operational town center, marketplace or warehouse of the player's, and none of the roads beside the port reaches a road beside one of them. Another port does not count as such a store. On an island without any of them the port SHALL report no road issue: it loads what stands beside it. The port's work MUST NOT change; it only reports.

#### Scenario: A port on its own road reports no route to storage
- **WHEN** a port has a road, and that road is not joined to the town center's road on the same island
- **THEN** the port's issue is no route to storage

#### Scenario: A joined port reports no issue
- **WHEN** the port's road reaches the town center's road
- **THEN** the port has no issue

#### Scenario: A colony port raises no false alarm
- **WHEN** a port on an island with only a farm and a road between the two is operational
- **THEN** the port has no issue

#### Scenario: A colony port with a warehouse it cannot reach
- **WHEN** a colony island holds a port and a warehouse of the player's on two separate roads
- **THEN** the port's issue is no route to storage
