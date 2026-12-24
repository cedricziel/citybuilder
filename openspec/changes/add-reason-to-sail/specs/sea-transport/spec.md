## ADDED Requirements

### Requirement: Sea path between two water tiles
The simulation SHALL find a path over water between two water tiles as a list of tiles whose straight segments all pass route validation. It SHALL be deterministic, SHALL use integer math only, and SHALL return nothing when no path exists. The query SHALL NOT change the world.

#### Scenario: Open water needs no stop
- **WHEN** a path is asked for between two water tiles with only water between them
- **THEN** it holds the two tiles and nothing else

#### Scenario: A path goes around a headland
- **WHEN** land lies on the straight line between two water tiles of the same sea
- **THEN** the path has at least one tile between them, and every segment is clear of land

#### Scenario: A lake has no way out
- **WHEN** a path is asked for from a lake to the open sea
- **THEN** there is none

#### Scenario: The same path every time
- **WHEN** the same path is asked for twice, in two worlds made from the same seed
- **THEN** both lists are equal

### Requirement: What a port can bring home
For an operational port of the player on an island other than home, the simulation SHALL say which goods it can bring home, and what stands in the way. **Home** is the player's island under the map's centre tile. The goods SHALL be those that a buffer or a production building of the player on the port's island holds, or that an operational building there makes, in this order: the player's culture's raw luxury, its finished luxury, then the others by units held, ties by catalog order. The home port SHALL be the operational player port on home with the shortest sea path, ties by lower ID. What stands in the way SHALL be the first of: no port at home, no sea path, no free ship. A free ship is an idle player ship without a route.

#### Scenario: A port offers what its island has
- **WHEN** a Northern European player's colony holds 12 hops and 20 wood, and nothing else
- **THEN** its port offers hops first, then wood

#### Scenario: A garden counts before its first harvest
- **WHEN** an operational hop garden stands on the colony and no hops have been picked
- **THEN** the port offers hops with 0 waiting

#### Scenario: No port at home is named first
- **WHEN** the player owns a port on the colony, no port at home and no free ship
- **THEN** the port says that home needs a port

#### Scenario: A home port offers nothing
- **WHEN** the goods of a port on the home island are read
- **THEN** there are none

### Requirement: Bring a good home
A `bringHome(port:good:)` command SHALL set up a route that carries the good from the port to the home port of "What a port can bring home", over the sea path there and back, and SHALL assign the free ship with the lowest ID. The route SHALL load the good up to the ship's capacity at the port, and unload it at the home port. The ship SHALL start at the first of the route's stops that it can reach in a straight line over water, or at the first stop when there is none. When something stands in the way, or the port cannot offer the good, the command SHALL change nothing.

A port that already has a route made this way SHALL get the good added to that route, for its ships, instead of a new route; each good SHALL then load at most the ship's capacity divided by the number of goods. A good the route already carries SHALL change nothing. A route SHALL count as made this way while it has exactly these two ports, loads at the first and unloads the same goods at the second, so the detailed editor's changes stay the player's.

#### Scenario: One command brings hops home
- **WHEN** the player owns an operational port on both islands and a free ship, the colony port holds 12 hops, and `bringHome` is applied with that port and hops
- **THEN** an active route with that ship exists, and the home port or a building at home holds hops within 1,200 ticks

#### Scenario: The route clears the land both ways
- **WHEN** island games with seeds 0 to 19 get a port on both islands and `bringHome` is applied
- **THEN** no segment of the route crosses land, the one from the last stop to the first included

#### Scenario: A second good shares the ship
- **WHEN** a port already brings hops home and `bringHome` is applied with that port and wood
- **THEN** there is still one route, which loads up to 50 hops and up to 50 wood

#### Scenario: Nothing happens without a free ship
- **WHEN** the player's only ship sails another route and `bringHome` is applied for a port without a home route
- **THEN** the world is unchanged

#### Scenario: Bringing home survives a save
- **WHEN** a world with a route made by `bringHome` is saved and loaded in mid-voyage
- **THEN** both worlds are equal after 1,000 more ticks
