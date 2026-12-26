## ADDED Requirements

### Requirement: Old forest grows back
On an island that is or was an island to settle, a tile that a lumberjack hut cleared SHALL become forest again 400 ticks later, when it is still grass and no building or road is on it. Otherwise it SHALL stay as it is, and SHALL NOT be tried again. Winter SHALL NOT slow it. The number SHALL be content. On every other island a cleared tile SHALL stay grass, as before.

#### Scenario: A felled tree comes back
- **WHEN** a hut on a settled island clears a tile and 400 ticks pass
- **THEN** the tile is forest again

#### Scenario: A hut lives without a forester
- **WHEN** a hut with 14 trees in reach works on a settled island for 6000 ticks without a forester
- **THEN** it has finished at least 190 cycles

#### Scenario: A road keeps its place
- **WHEN** a road is built on a cleared tile before the 400 ticks are over
- **THEN** the road stays, and the tile does not become forest after the road is removed

#### Scenario: The home forest does not grow back
- **WHEN** a hut on the home island clears a tile and 400 ticks pass
- **THEN** the tile is grass

#### Scenario: Growing back survives a save
- **WHEN** a game is saved 100 ticks after a tile was cleared on a settled island and is loaded
- **THEN** the tile is forest 300 ticks later
