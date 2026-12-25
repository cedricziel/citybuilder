## MODIFIED Requirements

### Requirement: Fair start sites

World generation SHALL place each island's town center on the nearest qualifying anchor to the island's centre target. The centre target SHALL be `(cx − 1, cy − 1)`, where `(cx, cy)` is the midpoint of the island's bounding box with integer division. Candidates SHALL be ordered by squared Euclidean distance to the target, then by `y`, then by `x`. The home island of an island game follows "Home town near the coast" first.

The **start area** of a town center with anchor `(ax, ay)` SHALL be the tiles from `(ax − 8, ay − 8)` to `(ax + 10, ay + 10)` that lie inside the map. An anchor SHALL qualify when every tile from `(ax − 1, ay − 1)` to `(ax + 3, ay + 3)` is unoccupied grass on that island, and its start area, counted as it would be after that anchor's starter grove is planted, holds at least 150 grass tiles and at most one quarter mountain tiles.

When no anchor qualifies, the town center SHALL go on the anchor, among those whose 5×5 square is unoccupied grass on the island, with the most grass tiles in its start area, ties broken by the candidate order. When no such anchor exists, it SHALL go on the first anchor in candidate order whose 3×3 footprint is unoccupied non-water land on the island. An island with no such anchor SHALL get no town center.

A town center's start is **fair** when, after world generation, its start area holds at least 150 grass tiles, at most one quarter mountain tiles, and a lumberjack hut site: a 2×2 anchor on unoccupied grass inside the start area whose catchment holds at least 12 unoccupied forest tiles.

#### Scenario: Single-island town center avoids the mountain core
- **WHEN** a new single-island game is created
- **THEN** every tile of the town center's footprint and of the ring around it is grass, and its start area holds at least 150 grass tiles and at most one quarter mountain tiles

#### Scenario: Town center takes the nearest qualifying site
- **WHEN** a new game is generated on an island whose centre target is surrounded by mountain and two qualifying anchors lie at squared distances 25 and 36 from it
- **THEN** the town center's anchor is the one at squared distance 25

#### Scenario: Ties between equally near sites go to the upper row
- **WHEN** two qualifying anchors lie at the same squared distance from the centre target, one with a smaller `y`
- **THEN** the town center's anchor is the one with the smaller `y`

#### Scenario: Fallback takes the grassiest all-grass site
- **WHEN** a new game is generated on an island where no anchor's start area holds 150 grass tiles, but some 5×5 squares are all grass
- **THEN** the town center stands on the 5×5 all-grass square whose start area holds the most grass

#### Scenario: Fallback without any all-grass square keeps the old rule
- **WHEN** a new game is generated on an island with no 5×5 square of grass but with free land for a 3×3 footprint
- **THEN** the island still gets a town center, on the first free 3×3 land anchor in candidate order

#### Scenario: Island too narrow for a town center gets none
- **WHEN** a new game is generated on an island 2 tiles wide and 5 tiles long
- **THEN** generation completes and the island has no town center

#### Scenario: Grass is counted after the grove is planted
- **WHEN** the anchor nearest the centre target has at least 150 grass tiles in its start area before its grove is planted but fewer after, and a farther anchor keeps at least 150 after its grove
- **THEN** the town center stands on the farther anchor

#### Scenario: Every start is fair across seeds
- **WHEN** a single-island game and archipelago games with seeds 0 to 49 at Easy, Normal and Hard are generated
- **THEN** every town center's start, the player's and each rival's, is fair, and no town center was placed by a fallback

### Requirement: Climate band metadata
Each `Island` SHALL carry a climate band attribute derived deterministically from world-gen (default rule: north half of the map → `temperate`, south half → `tropical`). The climate value MUST be `Codable` and MUST persist with the world. In an island game the home and colony islands follow "Home and colony islands" instead of the default rule, and climate decides where gardens grow. In every other game no rule SHALL depend on climate.

#### Scenario: Every island has a climate
- **WHEN** the island list is queried
- **THEN** every `Island` entry has a non-nil `climate` value drawn from the declared enum

#### Scenario: Climate persists across save/load
- **WHEN** a world is saved and loaded
- **THEN** every island's `climate` value in the loaded world equals the value in the saved world

### Requirement: Start placement independent of difficulty

Town center positions, starter groves and the resulting terrain SHALL depend only on the layout, the seed and whether the game is an island game. Difficulty and whether rivals are enabled SHALL change only who owns each town center, never where it or its grove is.

#### Scenario: Difficulty does not move town centers
- **WHEN** archipelago games with the same seed are created at Easy, Normal and Hard
- **THEN** their terrain is byte-identical and their town centers stand on the same anchors

#### Scenario: Rivals get the same start rule as the player
- **WHEN** an archipelago game with rivals and one without rivals are created with the same seed
- **THEN** every rival town center in the first stands on the anchor of the town center on the same island in the second, and its start is fair

## ADDED Requirements

### Requirement: Island games
A world SHALL carry a persisted flag that says whether it is an **island game**. Only a new sandbox game on the archipelago layout SHALL be one, and only when the caller asks for it. Single-island games, scenarios, campaign chapters and saves without the flag SHALL NOT be island games, and SHALL play exactly as before. The flag SHALL NOT change the generator's terrain.

#### Scenario: Other games are not island games
- **WHEN** a single-island game, the Island Rivalry scenario and a campaign chapter are created
- **THEN** none of them is an island game

#### Scenario: The classic archipelago is unchanged
- **WHEN** archipelago games with seeds 0 to 9 are created without asking for an island game
- **THEN** each world is equal to the one the build before this change creates

### Requirement: Home and colony islands
In an island game the home island SHALL be the one that contains the map's centre tile. The **colony island** SHALL be the smallest other island that holds a town center at world generation, ties going to the lower `IslandID`. The colony island's climate SHALL be the one the player's culture's garden needs, and the home island's climate SHALL be the other one. The colony island SHALL belong to the player at every difficulty.

#### Scenario: The luxury grows on the colony and not at home
- **WHEN** island games with seeds 0 to 49 are created for each of the four cultures
- **THEN** a colony island exists, the culture's garden can grow on it, and it cannot grow on the home island

#### Scenario: The colony belongs to the player on Hard
- **WHEN** island games with seeds 0 to 49 are created on Hard with rivals
- **THEN** the colony island's town center belongs to the player

### Requirement: Garden climates
The hop garden SHALL need a temperate island; the vineyard, the tea garden and the coffee grove SHALL need a tropical one. In an island game, placing a garden on an island of the other climate SHALL be rejected with `wrongClimate`, for every owner. The check SHALL come after every site rule and before the materials check. In every other game a garden SHALL grow on every island. The climates SHALL be content.

#### Scenario: Hops do not grow at home
- **WHEN** a Northern European player with Cultivation researched places a hop garden on free grass of the home island of an island game
- **THEN** the placement is rejected with `wrongClimate` naming the hop garden

#### Scenario: Hops grow on the colony
- **WHEN** the same player places a hop garden on free grass of the colony island, which holds the materials
- **THEN** the placement is allowed

#### Scenario: Gardens grow everywhere in other games
- **WHEN** a Northern European player places a hop garden on a tropical island of an archipelago game that is not an island game
- **THEN** the placement is allowed

### Requirement: Home town near the coast
In an island game the home island's town center SHALL stand near the coast that faces the colony island. The coast target SHALL be the tile 9 tiles inland from the first water tile on the straight line from the home island's centre target to the colony island's centre target. The town center SHALL take the first qualifying anchor of "Fair start sites", ordered by distance to the coast target, whose road ring is at most 10 road tiles from a tile beside a free port site. When no anchor has such a port site, "Fair start sites" SHALL apply unchanged. Every other island SHALL keep its site.

#### Scenario: The home port is within ten road tiles
- **WHEN** island games with seeds 0 to 49 are created
- **THEN** each home town center has a free port site at most 10 road tiles from its road ring

#### Scenario: A start on the coast is still fair
- **WHEN** island games with seeds 0 to 49 are created
- **THEN** every home town center's start is fair and has a mine site at most 10 road tiles away

#### Scenario: No port site keeps the old start
- **WHEN** an island game is generated on terrain where no anchor of the home island has a port site within 10 road tiles
- **THEN** the home town center stands where "Fair start sites" puts it

### Requirement: What an island game starts with
A new island game SHALL start with the technologies researched that unlock the port and its culture's garden and workshop (Seafaring and Cultivation), one idle player ship of the default class, and extra goods in the colony island's town center: at least 40 wood and 20 planks. The ship SHALL float on the water tile nearest the home town center, ties by `y`, then by `x`, from which a ship can reach the colony island's coast without crossing land. The amounts SHALL be content.

#### Scenario: A ship waits off the home coast
- **WHEN** an island game is created
- **THEN** the player owns exactly one ship, it is idle with empty cargo on a water tile, and a sea path leads from it to a water tile beside the colony island

#### Scenario: The colony can pay for its port
- **WHEN** an island game is created on Hard
- **THEN** the colony's town center holds at least 40 wood and 20 planks, and a port can be placed there without buying materials

#### Scenario: The first load's technologies are known
- **WHEN** an island game is created
- **THEN** Seafaring and Cultivation are researched, and no other technology that a new game of that age would not have

#### Scenario: The first load needs no library
- **WHEN** an island game of any culture is created and the player builds no library
- **THEN** a port and the culture's garden can be placed on the colony and its workshop at home, a free port site lies at home, and neither the port nor the lumberjack and the sawmill are locked
