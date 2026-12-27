## ADDED Requirements

### Requirement: The player's first sawmill needs no plank
While the player owns no other sawmill, standing or being built, a sawmill the player places SHALL cost its material cost without the planks. This SHALL be fixed when the sawmill is placed and SHALL be saved with it: its site SHALL never ask for, draw or be brought a plank, and SHALL be counted as using none. Every other sawmill SHALL cost its full material cost. A ruin is not a sawmill. The money cost SHALL not change.

#### Scenario: A town without a plank gets its sawmill
- **WHEN** the player places a sawmill on an island with 4 wood, no plank and no sawmill
- **THEN** the placement is allowed, the sawmill starts its building work and the island's wood is gone

#### Scenario: Planks in store stay there
- **WHEN** the player places their first sawmill on an island with 4 wood and 2 planks
- **THEN** the island still holds 2 planks

#### Scenario: The second sawmill needs its plank
- **WHEN** the player has one sawmill and places another on an island with 4 wood, no plank and no working sawmill
- **THEN** the placement is refused for 1 missing plank

#### Scenario: A sawmill under construction counts
- **WHEN** the first sawmill is still waiting for wood and the player places a second
- **THEN** the second costs 4 wood and 1 plank

#### Scenario: Two placements in one tick
- **WHEN** two sawmill placements are queued before the same tick
- **THEN** only the one applied first needs no plank

#### Scenario: A second sawmill does not change the first
- **WHEN** the first sawmill waits for wood, the second works and makes planks, and 4 wood reach the first
- **THEN** the first starts its building work and no plank was taken or brought to it

#### Scenario: A save made while it waits
- **WHEN** a waiting first sawmill is saved, loaded and given 4 wood
- **THEN** it starts its building work without a plank

#### Scenario: A burnt sawmill does not count
- **WHEN** the player's only sawmill is a ruin
- **THEN** a new sawmill costs 4 wood and no plank

#### Scenario: An older save
- **WHEN** a save without a waiver is loaded and saved again
- **THEN** it loads as before and no waiver is written

#### Scenario: An older app
- **WHEN** an app without the waiver reads a save with a waiting first sawmill
- **THEN** it ignores the waiver and the sawmill waits for its plank

#### Scenario: Demolishing returns nothing
- **WHEN** the player demolishes a first sawmill
- **THEN** no plank and no wood reaches the island's stores, and the next sawmill needs no plank

#### Scenario: Undo returns what the stores gave
- **WHEN** the player places a first sawmill on an island with 4 wood and 2 planks and takes it back
- **THEN** the island holds 4 wood and 2 planks

#### Scenario: The statistics count what was used
- **WHEN** a first sawmill is finished
- **THEN** the season's figures count 4 wood and no plank as used by construction

#### Scenario: A rival's first sawmill stays free
- **WHEN** a rival with no sawmill places one
- **THEN** it costs no materials at all
