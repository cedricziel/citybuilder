## ADDED Requirements

### Requirement: The missing road link of a building
For every building of the player's that has a road problem, the world SHALL answer which tiles are missing between it and the nearest road network that solves the problem. A road problem is no road beside it, for any kind of building, or no route to storage, or no road to a market. The answer SHALL name the missing tiles in order, their price, the building's own road, the network to reach, and the store or hub it leads to. The query MUST NOT change the world.

#### Scenario: Two tiles behind a watchtower
- **WHEN** a sawmill's road ends at `(3, 3)`, the town center's road begins at `(5, 4)`, and the tiles between are free
- **THEN** the link has 2 missing tiles, costs $10 and names the town center

#### Scenario: A building without any road
- **WHEN** a house stands 3 free tiles away from the town center's road and touches no road
- **THEN** the link starts at a tile beside the house and has 3 missing tiles

#### Scenario: A port without a road
- **WHEN** a port has no road beside it and the town center's road is 4 free tiles away
- **THEN** the link leads from the port to the town center's road and has 4 missing tiles

#### Scenario: Building the link solves the issue
- **WHEN** every missing tile of a sawmill's link is built and one tick runs
- **THEN** the sawmill's issue is not no route to storage

### Requirement: The missing link is the shortest that may be built
The link SHALL use only tiles on the building's island on which a road may be placed, and the player's own roads for free. It SHALL have the fewest missing tiles; ties go to the fewest road tiles in all, then the lowest `y`, then the lowest `x`. A link has at most 60 missing tiles. While such a network exists, a free tile beside an operational port without a road is as good an end; no other store without a road is.

#### Scenario: The link goes around a farm
- **WHEN** a farm stands on the straight line between the two roads
- **THEN** no missing tile lies under the farm, and all tiles of the link share edges

#### Scenario: A port without a road is nearer than the town
- **WHEN** a garden stands one free tile from a port without a road, and the town center's road is farther away
- **THEN** the link has 1 missing tile and names the port

#### Scenario: The same world gives the same link
- **WHEN** two links of equal length exist and the query runs twice, once after a save and load
- **THEN** both answers name the same tiles

### Requirement: A closed way names what blocks it
When no link can be built, the world SHALL answer with the way that crosses the fewest tiles on which a road may not be placed, and SHALL name each such tile with the reason a road is refused there. Ties go as for a free link. When there is no way of at most 60 tiles on the map, the answer SHALL hold no tiles and still name both roads.

#### Scenario: A row of houses closes the way
- **WHEN** houses close every free way between the two roads
- **THEN** the answer crosses the fewest occupied tiles and names each as occupied

#### Scenario: Water closes the way
- **WHEN** a channel one tile wide lies between the two roads
- **THEN** the answer names the channel's tile as water

#### Scenario: Too far apart
- **WHEN** every way between the two roads has more than 60 tiles
- **THEN** the answer has no tiles and names both roads
