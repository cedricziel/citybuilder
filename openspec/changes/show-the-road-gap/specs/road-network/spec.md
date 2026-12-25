## ADDED Requirements

### Requirement: The missing road link of a building
For a building of the player's whose issue is no road, no route to storage or no road to a market, the world SHALL answer which tiles are missing between it and the nearest road network that solves the issue. The answer SHALL name the missing tiles in order, their price, the building's own road, the network to reach, and the store or hub it leads to. The query MUST NOT change the world.

#### Scenario: Two tiles behind a watchtower
- **WHEN** a sawmill's road ends at `(3, 3)`, the town center's road begins at `(5, 4)`, and the tiles between are free
- **THEN** the link has 2 missing tiles, costs $10 and names the town center

#### Scenario: A building without any road
- **WHEN** a house stands 3 free tiles away from the town center's road and touches no road
- **THEN** the link starts at a tile beside the house and has 3 missing tiles

#### Scenario: Building the link solves the issue
- **WHEN** every missing tile of a sawmill's link is built and one tick runs
- **THEN** the sawmill's issue is not no route to storage

### Requirement: The missing link is the shortest that may be built
The link SHALL use only tiles on the building's island on which a road may be placed, and the player's own roads for free. It SHALL have the fewest missing tiles; ties go to the fewest road tiles in all, then the lowest `y`, then the lowest `x`. When no link of at most 60 missing tiles exists, the answer SHALL hold no missing tiles and still name both roads.

#### Scenario: The link goes around a farm
- **WHEN** a farm stands on the straight line between the two roads
- **THEN** no missing tile lies under the farm, and all tiles of the link share edges

#### Scenario: No free way
- **WHEN** water and buildings close every way between the two roads
- **THEN** the answer has no missing tiles and names both roads

#### Scenario: The same world gives the same link
- **WHEN** two links of equal length exist and the query runs twice, once after a save and load
- **THEN** both answers name the same tiles
