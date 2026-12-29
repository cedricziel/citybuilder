## MODIFIED Requirements

### Requirement: Forester plants forest

An operational forester SHALL plant one forest tile every 50 ticks. Planting SHALL turn into forest the first open grass tile in its catchment that lies in the catchment of a lumberjack hut of the same owner, standing or being built, scanning in row-major order. With no such tile, it SHALL plant the first open grass tile of its catchment. The catchment is every tile within 2 tiles (Chebyshev distance) of its footprint, the same as a lumberjack hut's. A tile is open when it is grass, no building occupies it, and it lies on an island the forester's owner owns. The forester SHALL need no road, no storage and no inputs. While its catchment holds no open grass, it SHALL plant nothing and its cycle progress SHALL NOT advance. Planting SHALL emit a `forestPlanted` event with the tile and the forester. Forest planted this way SHALL be harvested by lumberjack huts like any other forest.

#### Scenario: Forester plants the first open grass tile
- **WHEN** a forester with only grass around it and no lumberjack hut has been operational for 50 ticks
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

#### Scenario: Forester skips occupied and non-grass tiles
- **WHEN** a forester's catchment holds a road, a house, a beach tile and a mountain tile before its first grass tile in row-major order
- **THEN** its first planting turns that grass tile into forest and leaves the other tiles unchanged

#### Scenario: Forester without open grass plants nothing
- **WHEN** every tile in a forester's catchment is forest, water or occupied
- **THEN** after 120 ticks no tile has changed and no `forestPlanted` event was emitted

#### Scenario: Forester works without a road
- **WHEN** a forester with no road beside it has been operational for 50 ticks
- **THEN** it has planted one forest tile

#### Scenario: Forester and lumberjack hut sustain each other
- **WHEN** a lumberjack hut and a forester with overlapping catchments run for 2400 ticks on grass with no forest at the start, with the calendar inactive
- **THEN** the hut has completed at least 39 cycles, and after its first harvest its catchment is never without forest for longer than 50 ticks

#### Scenario: Forester never plants on a rival island
- **WHEN** a player forester's catchment reaches grass on a rival's island
- **THEN** it never plants there

### Requirement: Foresters plant at half pace in winter

While the calendar is active and the season is winter, a forester SHALL advance its cycle at half speed, as farms do.

#### Scenario: Forester takes twice as long in winter
- **WHEN** an operational forester starts a cycle at the beginning of winter with the calendar active
- **THEN** it plants its tile after 100 ticks

#### Scenario: Forester ignores winter with the calendar inactive
- **WHEN** a forester runs through winter with the calendar inactive
- **THEN** it plants a tile every 50 ticks

## ADDED Requirements

### Requirement: One forester supplies one lumberjack

One forester touching one lumberjack hut SHALL keep trees in the hut's reach through every season when at least 5 trees are left as it starts. With fewer, the hut's reach may go bare in winter, and then recovers.

#### Scenario: One forester keeps one lumberjack supplied all year
- **WHEN** a lumberjack hut with 9 trees in reach and a forester touching it work for four years with the calendar active
- **THEN** the hut always has a tree in reach, has at least 6 after the first year, and cuts at least 18 wood in every season

#### Scenario: A late forester still catches up
- **WHEN** a forester is built beside a lumberjack hut that has 2 of its 9 trees left, with the calendar inactive
- **THEN** the hut always has a tree in reach, and has 6 within two minutes

#### Scenario: A forester that comes in winter holds a wood of 5 trees
- **WHEN** a forester is built on the first day of winter beside a lumberjack hut that has 5 of its 9 trees left
- **THEN** the hut always has a tree in reach, and has 6 within a year

#### Scenario: A wood with fewer trees recovers after winter
- **WHEN** a forester is built on the first day of winter beside a lumberjack hut that has 2 of its 9 trees left
- **THEN** the hut's reach goes bare for a while, and has 6 trees within a year

### Requirement: What keeps a lumberjack in trees

The world SHALL tell, for a lumberjack hut of an owner, built or not, the first of these that holds: a forester of that owner, standing or being built, shares a tile with the hut's reach where a tree stands or can grow; the hut stands on an island whose felled trees grow back; such a forester's ground overlaps the reach but no tree can grow in the overlap; or the trees run out. The snapshot SHALL carry this for every player hut. The query MUST NOT change the world.

#### Scenario: A forester that can plant in reach keeps a lumberjack in trees
- **WHEN** a forester, standing or being built, shares open grass with a hut's reach
- **THEN** the hut's outlook is the forester

#### Scenario: A full wood shared with a forester still counts
- **WHEN** every tile a forester shares with a hut's reach holds a tree or a building, and one holds a tree
- **THEN** the hut's outlook is the forester

#### Scenario: A forester with no room in reach is told apart
- **WHEN** a forester's ground overlaps a hut's reach and no tree stands or can grow in the overlap
- **THEN** the hut's outlook is a forester without room

#### Scenario: Without a forester in reach the trees run out
- **WHEN** the only foresters are too far away or belong to a rival
- **THEN** the hut's outlook is that its trees run out

#### Scenario: Felled trees of an old forest come back
- **WHEN** a hut without a forester stands on an island that is or was to settle
- **THEN** the hut's outlook is that felled trees grow back

#### Scenario: The snapshot says what keeps each lumberjack in trees
- **WHEN** a player hut shares ground with a forester
- **THEN** the snapshot gives that outlook for the hut
