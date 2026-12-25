## ADDED Requirements

### Requirement: Rock is kept for mines

Placement SHALL be rejected with reason `rockKeptForMines` when a footprint tile is `mountain`, unless the building is a road, a shore building (one with a shore placement, such as the port), or one whose own required terrain is `mountain`. The rule SHALL hold for the player and for rivals.

#### Scenario: A house may not stand on rock

- **WHEN** the player places a house with one of its four tiles on rock
- **THEN** placement is rejected with `rockKeptForMines`, and a house beside the rock is allowed

#### Scenario: A road crosses rock

- **WHEN** the player places a road on a rock tile
- **THEN** placement is allowed

#### Scenario: A port stands on a rocky coast

- **WHEN** a port's land tiles are rock and its water tiles are water
- **THEN** its site is allowed

### Requirement: Buildings already on rock stay

A building that already stands on rock, in a running game or a loaded save, SHALL stay and keep working. Once it is demolished, or burnt down and cleared, its rock SHALL be refused like any other.

#### Scenario: A building already on rock keeps working

- **WHEN** a save holds a sheep farm whose tiles are rock
- **THEN** it loads, stays operational and goes on making wool

#### Scenario: A plot on rock is not built on again

- **WHEN** a house on rock burns down and the player clears the ruins
- **THEN** a new house there is rejected with `rockKeptForMines`
