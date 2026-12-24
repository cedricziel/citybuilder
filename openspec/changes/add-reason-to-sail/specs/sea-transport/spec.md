## MODIFIED Requirements

### Requirement: Ship state machine
A ship SHALL be in exactly one of four states: `.idle`, `.sailing`, `.docked`, `.returning`. Allowed transitions:
- `.idle → .sailing` when assigned a valid `.active` route.
- `.sailing → .docked` on arrival at a `.port` waypoint.
- `.docked → .sailing` when manifest execution at that port completes (all actions applied OR `dockTimeout` elapsed).
- `.sailing → .returning` when the route transitions to `.broken` or the next-waypoint port is removed.
- `.returning → .idle` on arrival at the nearest port that water leads to, or at once, where the ship is, when there is none.
- `.sailing → .idle` when no water leads to the ship's next waypoint. Its `routeID` is cleared.

#### Scenario: Idle ship transitions to sailing on route assignment
- **WHEN** an `.idle` ship is assigned to a route whose `validate(route:)` returns `.valid`
- **THEN** within one tick the ship's state is `.sailing` and `waypointIdx` is set to the first sea or port waypoint after the ship's current position

#### Scenario: Sailing ship docks on arrival at port waypoint
- **WHEN** a `.sailing` ship moves within arrival epsilon of a `.port` waypoint
- **THEN** within one tick the ship's state becomes `.docked`

#### Scenario: Broken route triggers returning state
- **WHEN** the route a `.sailing` ship is following transitions to `.broken`
- **THEN** within one tick the ship's state becomes `.returning`

#### Scenario: Returning ship becomes idle on reaching a port
- **WHEN** a `.returning` ship arrives within arrival epsilon of the port it heads for
- **THEN** within one tick the ship's state becomes `.idle` and its `routeID` is cleared

## ADDED Requirements

### Requirement: Sea path between two water tiles
The simulation SHALL find a path over water between two water tiles as a list of tiles whose straight segments all pass route validation in both directions. It SHALL be deterministic, SHALL use integer math only, and SHALL return nothing when no path exists. The query SHALL NOT change the world.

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

### Requirement: Ships keep to the water
A ship SHALL NOT cross land on any route, on the way to its route, between a route's last and first stop, or on its way back from a route that ended. When the straight line to its next target crosses land, it SHALL sail a sea path there instead. When that line is clear, it SHALL sail as before. The nearest port for a returning ship SHALL be the one with the shortest straight line among those that water leads to, ties by lower ID. The stops still to pass SHALL persist with the save. A ship that a save places over land SHALL leave it by the nearest water tile.

#### Scenario: A returning ship sails around an island
- **WHEN** a ship's route ends while an island lies between the ship and the only port
- **THEN** the ship is on a water tile at every tick until it reaches that port and is idle

#### Scenario: A ship joins an ordinary route around an island
- **WHEN** a ship that lies behind an island is assigned to an ordinary route
- **THEN** it is on a water tile at every tick on the way to the first stop, and on the way from the last stop back to the first

#### Scenario: No water leads to a port
- **WHEN** a returning ship lies on a lake without a port
- **THEN** it becomes idle where it is

#### Scenario: Stop and bring home again over land
- **WHEN** a save places a returning ship over an island, and `bringHome` is applied
- **THEN** the ship counts as free, leaves the land by the nearest water tile and sails to the port

### Requirement: What a port can bring home
For an operational port of the player on an island other than home, the simulation SHALL say which goods it can bring home, how many units of each wait, and what stands in the way. **Home** is the player's island under the map's centre tile. The goods SHALL be those that wait, or that an operational building of the player makes on the port's island, in this order: the player's culture's raw luxury, its finished luxury, then the others by units waiting, ties by catalog order. A unit **waits** when it lies in the port, or in another goods buffer of the player, ports left out, whose road network reaches the port, beyond what a hub keeps there for the houses it serves. The home port SHALL be the operational player port on home with the shortest sea path, ties by lower ID. What stands in the way SHALL be the first of: no port at home, no sea path, no ship at all, no free ship. A free ship is a player ship that is idle without a route, or on its way back from a route that ended, and from which a sea path leads to the port. A port that already has a home route needs no free ship.

The goods SHALL leave out those that the port's home route carries already. The same answer SHALL name home, what the port's home route carries with which ship, and, when the player's only ship sails another port's home route, that route's goods and island.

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

#### Scenario: What sails is not offered again
- **WHEN** hops already sail home from a port where 20 wood wait
- **THEN** the port offers wood only, and names hops and their ship as on the way

#### Scenario: The only ship is busy elsewhere
- **WHEN** the player's only ship brings hops home from one port, and another port on that island is asked
- **THEN** no free ship stands in the way, and the answer names the hops and their island

### Requirement: A place at the shore
For a port or a shipyard and an island, the simulation SHALL name the free site for it with the shortest road to that island's town center, ties by `y`, then by `x`. The road MAY use roads that exist and free land. A site that no road can reach SHALL come after all others. Research, terrain and the island's owner SHALL count as for a placement; money and materials SHALL NOT. An island's **harbour** SHALL be the player's port there with the lowest ID, or else that site for a port. Neither query SHALL change the world.

#### Scenario: The place nearest the town by road
- **WHEN** a place for a port is asked for on the colony island, whose town center stands near one shore
- **THEN** the site lies on that shore, and a port can be placed there

#### Scenario: A port that stands is the harbour
- **WHEN** the player has a port on the colony island
- **THEN** the harbour of that island is that port

### Requirement: Bring a good home
A `bringHome(port:good:)` command SHALL make a **home route**: a route, marked as such in the save, that carries the good from the port to the home port of "What a port can bring home", over the sea path there and back, with the free ship of the lowest ID. The ship SHALL sail to the port over the sea path from where it lies, and then along the route. It SHALL reach each stop exactly before it turns to the next, so that no leg crosses land. The way to the port SHALL persist with the save. When something stands in the way, or the port cannot offer the good, the command SHALL change nothing.

A port SHALL have at most one home route. For a port that has one, the command SHALL add the good to it, for the same ships; a good it already carries SHALL change nothing. A home route that is broken or has no ship counts as none, and the command SHALL replace it. Each good SHALL load at most the ship's capacity divided by the number of goods. `EditRoute` on a home route SHALL turn it into an ordinary route. Routes from before this change are ordinary routes and SHALL sail as they did.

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

#### Scenario: A ship behind an island sails around it
- **WHEN** the free ship lies on the far side of the home island, where no stop of the route can be reached in a straight line over water, and `bringHome` is applied
- **THEN** the ship is on a water tile at every tick until it has loaded at the port

#### Scenario: A ship on a lake is not free
- **WHEN** the player's idle ship with the lowest ID lies on water that no sea path joins to the port
- **THEN** it does not count as free for that port, and `bringHome` takes the next free ship that can reach the port, or changes nothing when there is none

#### Scenario: Nothing happens without a free ship
- **WHEN** the player's only ship sails another route and `bringHome` is applied for a port without a home route
- **THEN** the world is unchanged

#### Scenario: A stopped ship is free at once
- **WHEN** the player stops a home route and brings the same good home again while the ship is on its way back
- **THEN** a new home route exists, and that ship sails it

#### Scenario: The time to the first load
- **WHEN** a new home route starts at a port that holds a full load
- **THEN** the simulation names the ticks until the first load is home, to within half a second at 1×

#### Scenario: Bringing home survives a save
- **WHEN** a world with a home route is saved and loaded in mid-voyage
- **THEN** both worlds are equal after 1,000 more ticks

### Requirement: Take a good off a home route
A `leaveHomeGood(port:good:)` command SHALL take the good off the port's home route and leave the other goods and the ship as they are. Taking off the last good SHALL delete the route. When the route does not carry the good, the command SHALL change nothing.

#### Scenario: Taking a good off leaves the others
- **WHEN** a home route carries hops and wood, and `leaveHomeGood` is applied with wood
- **THEN** the route equals the one before wood was added

### Requirement: A home route keeps moving
On a home route a ship at a port SHALL try every action of that port in the same tick, and SHALL sail on as soon as one of them moved a unit, so a good that has run out does not hold back the others. When none moved a unit, it SHALL wait, trying again each tick, for at most the dock timeout. At the home port it SHALL unload every good on board, goods from an earlier route included, and a ship with nothing on board SHALL sail on at once. Ordinary routes SHALL keep "Dock timeout policy" as it stands.

#### Scenario: An empty store of wood does not hold the hops
- **WHEN** a home route carries hops and wood, and the port holds 10 hops and no wood
- **THEN** the ship loads 10 hops and sails in the same tick

#### Scenario: A ship waits for the first harvest
- **WHEN** the port holds none of the route's goods
- **THEN** the ship stays docked, and sails in the tick after the first unit arrives

#### Scenario: Left-over cargo goes ashore
- **WHEN** a ship with 40 wood on board from a stopped route brings hops home on a new one
- **THEN** its first call at home unloads the wood too

#### Scenario: An empty ship does not wait at home
- **WHEN** a ship on a home route reaches the home port with nothing on board
- **THEN** it sails on in the same tick

### Requirement: A port gathers for its home route
While a port has an active home route, carriers SHALL bring the goods it loads from the player's other goods buffers on its road network, except ports, nearest first, until the port holds as much of each good as the route loads of it, or the port's limit for that good. One load of a good SHALL be on its way at a time: a basket of up to 10 units, or the owner's cart on a long road. A hub SHALL give only what it holds above its reserve for the houses it serves; it would fetch the rest back from the port. A port without a home route SHALL gather nothing new.

#### Scenario: Wood walks from the town center to the ship
- **WHEN** a home route loads wood, the port holds none, and a town center on the same road holds 20 wood
- **THEN** carriers bring wood to the port until the town center has none left

#### Scenario: Stopping the route stops the carriers
- **WHEN** the home route is deleted
- **THEN** no further carrier leaves for the port for that good

#### Scenario: A town keeps what its houses eat
- **WHEN** a home route loads food, and a town center on the same road holds 30 food and serves a house
- **THEN** the port gets at most what the town center holds above its reserve
