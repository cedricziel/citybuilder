## ADDED Requirements

### Requirement: Islands that belong to nobody
In an island game created with islands to settle, every island other than home, the colony island and a rival's island SHALL be an **island to settle**. It SHALL have no owner and no town center, and its town center site SHALL be kept with the game. Placing a building or a road there SHALL be rejected with a reason that names the island, for every owner. The islands and their sites SHALL persist with the save.

#### Scenario: The hops island stays free
- **WHEN** an island game with islands to settle is created at any difficulty
- **THEN** the colony island belongs to the player and is not to settle

#### Scenario: Nobody builds there
- **WHEN** the player places a port or a road on an island to settle
- **THEN** it is rejected with the reason that nobody lives there yet, and nothing is paid

#### Scenario: Other games have none
- **WHEN** a single-island game, a scenario, a chapter and a classic archipelago game are created
- **THEN** none has an island to settle

### Requirement: The offer and its price
The game SHALL offer one island at a time: of the islands to settle, the one with the shortest sea path from home, ties to the lower `IslandID`. The price SHALL be $10,000, and $5,000 more for each island the player has settled in this game. The price SHALL include the settlers, a ship of the default class, 40 wood and 20 planks. Sending SHALL need the price and $1,000 more in the till. All numbers SHALL be content.

#### Scenario: The offer opens at the price and the reserve
- **WHEN** the till holds $10,999, and then $11,000
- **THEN** sending the settlers is rejected first and accepted then, and $1,000 is left

#### Scenario: The second island costs more
- **WHEN** the player has settled one island
- **THEN** the offer names another island at $15,000 and opens at $16,000

#### Scenario: Nothing of the town's is used
- **WHEN** the only ship sails a route, the stores hold no wood and no planks, and the settlers are sent
- **THEN** the route goes on, the stores are unchanged, and a new ship sails

#### Scenario: No island is left
- **WHEN** the player has settled every island to settle
- **THEN** there is no offer

### Requirement: The voyage
Sending the settlers SHALL take the price and put their ship on the water, at the player's home port, or without one on the water tile where a new island game's first ship starts. The ship SHALL sail the sea path to the island by itself and SHALL take no other order until it lands. One voyage SHALL be under way at a time, and its island SHALL be reserved. When no sea path exists, sending SHALL be rejected and nothing paid. The voyage SHALL persist with the save.

#### Scenario: Settlers sail without a home port
- **WHEN** a player without a port sends settlers
- **THEN** their ship starts off the home coast and reaches the island

#### Scenario: One voyage at a time
- **WHEN** settlers are under way and the till holds $20,000
- **THEN** a second sending is rejected and nothing is paid

#### Scenario: No way across the sea
- **WHEN** no sea path leads to the island
- **THEN** sending is rejected with that reason, and the till is unchanged

#### Scenario: A voyage survives a save
- **WHEN** a game is saved while settlers sail, and is loaded
- **THEN** they land at the same tick as without the save

### Requirement: Nothing is lost before the landing
Until the landing the player SHALL be able to call the settlers back. The full price SHALL be back in the till at once, the ship and what it carries SHALL leave the game, and the island SHALL be offered again at the same price. If the ship can't land, the same SHALL happen by itself. An island that is not free any more SHALL NOT be paid for.

#### Scenario: Called back
- **WHEN** the player pays $10,000 with $11,640 in the till and calls the settlers back later
- **THEN** the till holds $10,000 more than just before, the ship is gone, and the offer names the same island at $10,000

#### Scenario: They cannot land
- **WHEN** the island's site is taken when the ship arrives
- **THEN** the full price is back, and the island game notes that the settlers came back

#### Scenario: Somebody else is there first
- **WHEN** the offered island gets an owner while the player is saving
- **THEN** the offer names the next island, and the till is unchanged

#### Scenario: Too late to call back
- **WHEN** the settlers have landed
- **THEN** calling them back is rejected

### Requirement: The landing
When the ship reaches the island's coast, the island SHALL become the player's for good. A town center SHALL be built on its site in 100 ticks, without cost or materials, and SHALL then hold 40 wood and 20 planks. The ship SHALL lie at anchor there as the player's own.

#### Scenario: A port at once
- **WHEN** the town center of a newly settled island is finished
- **THEN** it holds 40 wood and 20 planks, and a port and a lumberjack hut can be placed there without buying materials

#### Scenario: The ship stays
- **WHEN** the settlers have landed
- **THEN** the player owns one ship more than before sending, it is idle, and it can take a route

#### Scenario: Wood comes home
- **WHEN** the new island has a port and a hut, home has a port, and the player taps "Bring wood home"
- **THEN** the ship brings wood to the home port

### Requirement: Old games keep their islands
A save without islands to settle SHALL load with none. Every island that belonged to the player SHALL stay the player's, with and without buildings, for free. Such a game SHALL have no offer, and its trees SHALL NOT grow back.

#### Scenario: A town on another island
- **WHEN** a save from before this change is loaded in which the player has a port on a third island
- **THEN** the island is the player's, the till is unchanged, and there is no offer

#### Scenario: An untouched free island
- **WHEN** a save from before this change is loaded with a free island without the player's buildings
- **THEN** the player can build there, and nothing is to pay

### Requirement: The prices are checked by games that settle
A sweep SHALL play the first hour with a scripted player that settles an island by the player's own commands and brings its wood home, for a small and a growing town, at every difficulty and seeds 0 to 9, each beside the same game without settling. On Normal every game SHALL settle at least one island in the hour.

#### Scenario: The sweep really settles
- **WHEN** the sweep plays seed 0 on Normal
- **THEN** its line reports a landing, a port and a hut on the island, and wood unloaded at home

### Requirement: What the prices must keep
In the sweep's games on Normal a small town SHALL end the first hour with less than $15,000 after settling one island and less than $5,000 after two. The sweep SHALL report the same numbers for Easy and Hard without failing on them. At every difficulty no game SHALL go bankrupt, and no till SHALL fall below zero in the 6000 ticks after paying.

#### Scenario: Paying ruins nobody
- **WHEN** a small town on Hard pays as soon as the offer opens
- **THEN** its till stays at or above zero for the next 6000 ticks

#### Scenario: Easy and Hard are reported
- **WHEN** no small town on Hard settles an island within the hour
- **THEN** the sweep reports 0 of 10 purchases and the money at minute 60 for Hard, and does not fail

### Requirement: Settling delays no merchants
In the sweep's growing towns, at each difficulty, each map's game with settling SHALL be compared with that map's own game without it, for the time of the Renaissance and for the time of the 40th merchant: the difference is how much later the settlers get there. The middle of the maps' differences SHALL be no later than 0 ticks. On no single map SHALL the difference be more than 600 ticks. A town that does not get there within the hour while its twin does SHALL count as later than any limit. A town that gets there while its twin does not SHALL count as earlier than any, and two towns that both do not SHALL count as level. The sweep SHALL list every map that is later than its twin, with both times.

#### Scenario: A few ticks later is no failure
- **WHEN** one map's Renaissance comes 40 ticks later than its twin's, and the middle map's difference is 0
- **THEN** the gate holds, and the sweep lists that map with both times

#### Scenario: One map far behind
- **WHEN** one map's 40th merchant comes 601 ticks later than its twin's, and the middle map is earlier than its twin
- **THEN** the gate fails and names that map

#### Scenario: The middle map slips
- **WHEN** no map is more than 600 ticks later and the middle map's Renaissance is later than its twin's
- **THEN** the gate fails

#### Scenario: Medians from different maps are no failure
- **WHEN** the median Renaissance of the settlers is later than the median of the twins, and the middle map's difference is 0
- **THEN** the gate holds

#### Scenario: A town that never gets there
- **WHEN** one map's settlers never get their 40th merchant and its twin does
- **THEN** the gate fails and names that map
