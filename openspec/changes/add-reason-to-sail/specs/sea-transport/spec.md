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
For an operational port of the player on an island other than home, the simulation SHALL say which goods it can bring home, how many units of each wait, and what stands in the way. **Home** is the player's island under the map's centre tile. The goods SHALL be those that wait, or that an operational building of the player makes on the port's island, in this order: the player's culture's raw luxury, its finished luxury, then the others by units waiting, ties by catalog order. A unit **waits** when it lies in the port, or in another goods buffer of the player whose road network reaches the port. The home port SHALL be the operational player port on home with the shortest sea path, ties by lower ID. What stands in the way SHALL be the first of: no port at home, no sea path, no free ship. A free ship is an idle player ship without a route. A port that already has a home route needs no free ship.

#### Scenario: A port offers what its island has
- **WHEN** a Northern European player's colony port holds 12 hops, and the colony's town center, linked to it by road, holds 20 wood
- **THEN** the port offers hops with 12 waiting first, then wood with 20 waiting

#### Scenario: Goods without a road do not wait
- **WHEN** no road links the colony's town center, which holds 20 wood, to the port
- **THEN** the port does not offer wood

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
A `bringHome(port:good:)` command SHALL make a **home route**: a route, marked as such in the save, that carries the good from the port to the home port of "What a port can bring home", over the sea path there and back, with the free ship of the lowest ID. The ship SHALL start at the first of the route's stops that it can reach in a straight line over water, or at the first stop when there is none. When something stands in the way, or the port cannot offer the good, the command SHALL change nothing.

A port SHALL have at most one home route. For a port that has one, the command SHALL add the good to it, for the same ships; a good it already carries SHALL change nothing. Each good SHALL load at most the ship's capacity divided by the number of goods. `EditRoute` on a home route SHALL turn it into an ordinary route. Routes from before this change are ordinary routes and SHALL sail as they did.

#### Scenario: One command brings hops home
- **WHEN** the player owns an operational port on both islands and a free ship, the colony port holds 12 hops, and `bringHome` is applied with that port and hops
- **THEN** an active home route with that ship exists, and 12 hops have been unloaded at home within 1,200 ticks

#### Scenario: The route clears the land both ways
- **WHEN** island games with seeds 0 to 19 get a port on both islands and `bringHome` is applied
- **THEN** no segment of the route crosses land, the one from the last stop to the first included

#### Scenario: A second good shares the ship
- **WHEN** a port already brings hops home and `bringHome` is applied with that port and wood while the ship is at sea
- **THEN** there is still one route and one ship, and the route loads up to 50 hops and up to 50 wood

#### Scenario: The same good changes nothing
- **WHEN** a port already brings hops home and `bringHome` is applied with that port and hops
- **THEN** the world is unchanged

#### Scenario: Nothing happens without a free ship
- **WHEN** the player's only ship sails another route and `bringHome` is applied for a port without a home route
- **THEN** the world is unchanged

#### Scenario: Bringing home survives a save
- **WHEN** a world with a home route is saved and loaded in mid-voyage
- **THEN** both worlds are equal after 1,000 more ticks

### Requirement: A home route keeps moving
On a home route a ship at a port SHALL try every action of that port in the same tick, and SHALL sail on as soon as one of them moved a unit, so a good that has run out does not hold back the others. When none moved a unit, it SHALL wait, trying again each tick, for at most the dock timeout. At the home port it SHALL unload every good on board, goods from an earlier route included. Ordinary routes SHALL keep "Dock timeout policy" as it stands.

#### Scenario: An empty store of wood does not hold the hops
- **WHEN** a home route carries hops and wood, and the port holds 10 hops and no wood
- **THEN** the ship loads 10 hops and sails in the same tick

#### Scenario: A ship waits for the first harvest
- **WHEN** the port holds none of the route's goods
- **THEN** the ship stays docked, and sails in the tick after the first unit arrives

#### Scenario: Left-over cargo goes ashore
- **WHEN** a ship with 40 wood on board from a stopped route brings hops home on a new one
- **THEN** its first call at home unloads the wood too

### Requirement: A port gathers for its home route
While a port has an active home route, carriers SHALL bring the goods it loads from the player's other goods buffers on its road network, except ports, nearest first, until the port holds as much of each good as the route loads of it, or the port's limit for that good. One load of a good SHALL be on its way at a time. A port without a home route SHALL gather nothing new.

#### Scenario: Wood walks from the town center to the ship
- **WHEN** a home route loads wood, the port holds none, and a town center on the same road holds 20 wood
- **THEN** carriers bring wood to the port until the town center has none left

#### Scenario: Stopping the route stops the carriers
- **WHEN** the home route is deleted
- **THEN** no further carrier leaves for the port for that good
