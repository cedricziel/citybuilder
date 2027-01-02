## MODIFIED Requirements

### Requirement: Buildings report what stops them

The world SHALL report, for each operational player house, producer and forester, the first issue that stops it. A forester's only issue SHALL be no open grass in its catchment; it needs no road and no route to storage. For houses and producers, issues SHALL be checked in this order: no road beside it; for a lumberjack hut with no unoccupied forest in its catchment, no trees in reach, or no room for trees when a forester's ground overlaps its reach and no tree can grow there, and neither while a forester can grow one there (`forestry` / What keeps a lumberjack in trees); its road does not reach a road beside an operational warehouse, port or town center; for a producer whose own stockpile has no room for a cycle's output, output stuck, naming the good it makes that it holds most of (the first in catalog order on a tie), since inputs could not help it; for a producer, inputs short of its recipe (listing the short goods). A building with none of these SHALL have no issue. The query MUST NOT change the world, and the snapshot SHALL carry its result.

#### Scenario: A producer without a road reports no road
- **WHEN** a farm has no road beside it
- **THEN** its issue is no road

#### Scenario: A producer off the storage network reports no route to storage
- **WHEN** a farm's road and a warehouse's road are not connected
- **THEN** the farm's issue is no route to storage

#### Scenario: A producer on the storage network reports no issue
- **WHEN** a farm and a warehouse share a road
- **THEN** the farm has no issue

#### Scenario: A lumberjack without forest reports no trees in reach
- **WHEN** a road-connected lumberjack hut has no forest within its catchment and no forester in reach
- **THEN** its issue is no trees in reach

#### Scenario: A producer with a full store reports its output stuck
- **WHEN** a connected farm's store holds 16 food
- **THEN** its issue is output stuck, naming food

#### Scenario: A producer short of inputs reports the missing goods
- **WHEN** a connected sawmill holds no wood
- **THEN** its issue is missing inputs: wood

#### Scenario: A producer full of output reports it stuck, not short
- **WHEN** a connected sawmill holds 16 planks and no wood
- **THEN** its issue is output stuck, naming planks

#### Scenario: A house off the storage network reports no route to storage
- **WHEN** a house's road and a warehouse's road are not connected
- **THEN** the house's issue is no route to storage

#### Scenario: The snapshot carries building issues
- **WHEN** a farm without a road is in the world
- **THEN** the snapshot's building issues map the farm to no road

#### Scenario: A forester without open grass reports no room to plant
- **WHEN** every tile in an operational forester's catchment is forest or occupied
- **THEN** its issue is no room to plant

#### Scenario: A forester without a road reports no issue
- **WHEN** an operational forester has no road beside it and open grass in its catchment
- **THEN** it has no issue

#### Scenario: A bare lumberjack waits for its forester without an issue
- **WHEN** a lumberjack hut has no tree in reach and a forester can grow one there
- **THEN** it reports no issue

#### Scenario: A bare lumberjack whose forester has no room reports it
- **WHEN** a lumberjack hut has no tree in reach, and the forester whose ground overlaps it finds no room there
- **THEN** its issue is no room for trees
