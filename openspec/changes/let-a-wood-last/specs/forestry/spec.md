## MODIFIED Requirements

### Requirement: Forester plants forest

An operational forester SHALL plant one forest tile every 40 ticks. Planting SHALL turn into forest the first open grass tile in its catchment that lies in the catchment of a lumberjack hut of the same owner, standing or being built, scanning in row-major order. With no such tile, it SHALL plant the first open grass tile of its catchment. The catchment is every tile within 2 tiles (Chebyshev distance) of its footprint, the same as a lumberjack hut's. A tile is open when it is grass, no building occupies it, and it lies on an island the forester's owner owns. The forester SHALL need no road, no storage and no inputs. While its catchment holds no open grass, it SHALL plant nothing and its cycle progress SHALL NOT advance. Planting SHALL emit a `forestPlanted` event with the tile and the forester. Forest planted this way SHALL be harvested by lumberjack huts like any other forest.

#### Scenario: Forester plants the first open grass tile
- **WHEN** a forester with only grass around it and no lumberjack hut has been operational for 40 ticks
- **THEN** the top-left open grass tile of its catchment is forest, and the tick emits `forestPlanted` for that tile

#### Scenario: Forester plants within a lumberjack's reach first
- **WHEN** a lumberjack hut of the same owner, standing or being built, reaches part of a forester's catchment, and an open grass tile outside that part comes first in row-major order
- **THEN** the forester's planting turns the first open grass tile in the hut's reach into forest

#### Scenario: A rival's lumberjack doesn't draw a forester
- **WHEN** only a rival's lumberjack hut reaches a player forester's catchment
- **THEN** the forester plants the first open grass tile of its catchment

#### Scenario: A forester goes on elsewhere once the lumberjack's reach is full
- **WHEN** a lumberjack hut's reach holds no open grass, and the forester's catchment has open grass outside it
- **THEN** the forester plants the first of those tiles

#### Scenario: A late forester plants where the lumberjack reaches
- **WHEN** a forester is built beside a lumberjack hut that has felled its trees
- **THEN** its first three plantings are all in the hut's reach

#### Scenario: Forester skips occupied and non-grass tiles
- **WHEN** a forester's catchment holds a road, a house, a beach tile and a mountain tile before its first grass tile in row-major order
- **THEN** its first planting turns that grass tile into forest and leaves the other tiles unchanged

#### Scenario: Forester without open grass plants nothing
- **WHEN** every tile in a forester's catchment is forest, water or occupied
- **THEN** after 80 ticks no tile has changed and no `forestPlanted` event was emitted

#### Scenario: Forester works without a road
- **WHEN** a forester with no road beside it has been operational for 40 ticks
- **THEN** it has planted one forest tile

#### Scenario: Forester and lumberjack hut sustain each other
- **WHEN** a lumberjack hut and a forester with overlapping catchments run for 2400 ticks on grass with no forest at the start, with the calendar inactive
- **THEN** the hut has completed at least 50 cycles, and after its first harvest its catchment is never without forest for longer than 40 ticks

#### Scenario: Forester never plants on a rival island
- **WHEN** a player forester's catchment reaches grass on a rival's island
- **THEN** it never plants there
