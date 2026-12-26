## MODIFIED Requirements

### Requirement: World layout
The game SHALL support one of two named world layouts: `single-island` (one contiguous landmass) or `archipelago` (several disjoint landmasses separated by water). Each new game SHALL also have map settings, which choose the `classic` map of that layout or a `generated` one. Both are fixed at new-game creation. Two worlds created with the same layout, map settings, seed and terrain directives MUST have byte-identical terrain.

#### Scenario: Single-island layout deterministic per seed
- **WHEN** two `single-island` worlds are created with the same seed, the same map settings and no terrain directives
- **THEN** their terrain layouts are byte-for-byte identical

#### Scenario: Archipelago layout deterministic per seed
- **WHEN** two `archipelago` worlds are created with the same seed, the same map settings and no terrain directives
- **THEN** their terrain layouts are byte-for-byte identical

#### Scenario: Different layouts diverge under the same seed
- **WHEN** a `single-island` world and an `archipelago` world are both created with the same seed
- **THEN** their terrain layouts differ (no requirement of overlap)

#### Scenario: Map persists across save/load
- **WHEN** a save is loaded
- **THEN** the terrain of the world matches the terrain at the time the save was written

#### Scenario: Layout choice persists across save/load
- **WHEN** a save is loaded
- **THEN** the world's `layout` field matches the value at the time the save was written

### Requirement: Start placement independent of difficulty
Town center positions, starter groves and the resulting terrain SHALL depend only on the layout, the map settings, the seed and the terrain directives. Difficulty and whether rivals are enabled SHALL change only who owns each town center, never where it or its grove is, nor which generation attempt passes.

#### Scenario: Difficulty does not move town centers
- **WHEN** archipelago games with the same seed are created at Easy, Normal and Hard
- **THEN** their terrain is byte-identical and their town centers stand on the same anchors

#### Scenario: Rivals get the same start rule as the player
- **WHEN** an archipelago game with rivals and one without rivals are created with the same seed
- **THEN** every rival town center in the first stands on the anchor of the town center on the same island in the second, and its start is fair

#### Scenario: Generated starts do not depend on difficulty
- **WHEN** generated archipelago games with the same seed and map settings are created at Easy, Normal and Hard
- **THEN** their terrain is byte-identical, their town centers stand on the same anchors, and they record the same attempt

## ADDED Requirements

### Requirement: Map settings
A new game SHALL take map settings made of a style (`classic` or `generated`), a size (`small`, `medium` or `large`) and an island count: 1 for a generated single island, 3 to 7 for a generated archipelago. A new game created without them SHALL be classic. The world SHALL record the settings it was asked for, and the generation attempt that passed, or none when the map is classic.

#### Scenario: Map settings persist across save/load
- **WHEN** a generated archipelago world with Large size and 6 islands is saved and loaded
- **THEN** the loaded world records a generated style, Large size, 6 islands and the same attempt

### Requirement: Classic maps stay
The classic style SHALL build the maps from before this change with their own generators, ignoring size and island count: a 96×96 single island that is the same for every seed, and a 300×300 archipelago of five fixed islands whose forest and mountain dots follow the seed.

#### Scenario: A new game without map settings is classic
- **WHEN** a single-island game and an archipelago game are created with seed 0 and no map settings
- **THEN** their terrain hashes equal the hashes recorded from `main` before this change, and both record the classic style and no attempt

#### Scenario: The classic island list is unchanged
- **WHEN** a classic archipelago game is created for seed 0xC17B
- **THEN** its terrain hash and its islands' IDs, tile counts and bounding boxes equal those recorded from `main` before this change

### Requirement: Generated map sizes
A generated map SHALL be square. A single island's side SHALL be 80 tiles when small, 96 when medium and 128 when large; an archipelago's SHALL be 240, 300 and 360.

#### Scenario: Generated map sides follow the size
- **WHEN** generated games are created for each layout and each size with seed 3
- **THEN** each world's width and height equal the side in the table for its layout and size

### Requirement: Seeded island outlines
A generated island's outline SHALL come from the seed through integer value noise laid over an ellipse. Making a generated map MUST NOT use floating-point numbers, platform random sources or unordered collection iteration, so macOS and Linux produce byte-equal terrain.

#### Scenario: Different seeds give different outlines
- **WHEN** generated single-island games with Medium size are created for seeds 1 and 2
- **THEN** their land masks (land or water per tile) differ

#### Scenario: Outlines are not ellipses
- **WHEN** generated single-island games with Medium size are created for seeds 0 to 19
- **THEN** each island's coast has at least one bay and one headland: walking 32 evenly spaced directions from the island's center, the farthest land tile on some direction is at least 1.25 times as far as on some other direction, after scaling by the ellipse's radii

#### Scenario: Generated terrain is pinned
- **WHEN** a generated single-island game at Medium size and a generated archipelago game at Medium size with 5 islands are created for seed 1
- **THEN** their terrain hashes equal the pinned golden values

### Requirement: Generated islands are whole
Each generated island SHALL be one connected landmass with no water inside it: after the raw outline, generation SHALL smooth it, remove one-tile spurs, fill one-tile notches and lakes, and keep only the largest landmass.

#### Scenario: Generated islands have no lakes and no islets
- **WHEN** generated games are created for both layouts at Medium size with seeds 0 to 19
- **THEN** every water tile is connected to the map's edge by water, and the island list has as many entries as the requested island count

### Requirement: Seeded archipelago placement
A generated archipelago SHALL put its home island on the map's centre tile and the other islands at seeded positions with seeded radii. The land of two islands SHALL be at least 10 tiles apart in a straight line, and at least 6 tiles from the map's 3-tile water border, so the sea is one connected body. When an island cannot be placed in 200 tries, that generation attempt SHALL fail.

#### Scenario: The home island covers the map's centre
- **WHEN** generated archipelago games are created for seeds 0 to 19 at every size and island count
- **THEN** the map's centre tile lies on an island, and the player's home town center stands on that island

#### Scenario: Island count follows the settings
- **WHEN** generated archipelago games at Medium size are created with 3, 4, 5, 6 and 7 islands for seed 8
- **THEN** each world's island list has exactly the requested number of islands

#### Scenario: The sea is one body
- **WHEN** generated archipelago games are created for seeds 0 to 19 at Medium size with 7 islands
- **THEN** all water tiles form one 4-connected component and every island has a water tile beside it

#### Scenario: Islands keep a channel between them
- **WHEN** generated archipelago games are created for seeds 0 to 19 at Small size with 7 islands
- **THEN** every land tile lies at least 10 tiles, in a straight line, from every land tile of another island

### Requirement: Terrain on generated islands
Inside each generated island, land at most 2 tiles from water, by Chebyshev distance, SHALL be beach. Then, by counting rather than by threshold, the island's tiles at least 5 from water with the highest mountain noise SHALL become mountain, 8% of the island's land tiles, and of the remaining non-beach tiles those with the highest forest noise SHALL become forest, 22% of the island's land tiles. Ties go by `y`, then `x`. The rest SHALL be grass.

#### Scenario: Shares are counted
- **WHEN** a generated archipelago game at Medium size with 5 islands is created for seed 4, and its terrain is inspected before town centers, groves and mine sites are placed
- **THEN** on every island the mountain tiles are 8% of its land tiles, rounded down, or every tile at least 5 from water when there are fewer, and the forest tiles are 22%, rounded down

#### Scenario: Mountains stay inland
- **WHEN** the same generator terrain is inspected
- **THEN** no mountain tile lies within 4 tiles of water, and every land tile within 2 tiles of water is beach

### Requirement: Generated maps are validated
A generated world SHALL pass when it has the requested number of islands, each with one town center; every start is fair; every town center has a mine site at most 10 road tiles from its road ring, and a site for a port on its island at most 40 tiles (Chebyshev) from its anchor; and all water is one connected sea. An archipelago's centre tile SHALL be land. Sites SHALL be judged by the ground, whoever owns the island and whatever is researched.

#### Scenario: The validator catches an unfair start
- **WHEN** the validator checks a world whose only town center has 120 grass tiles in its start area
- **THEN** it reports an unfair start for that town center

#### Scenario: The validator catches a split sea
- **WHEN** the validator checks a world with a pond of water that no water path joins to the rest of the sea
- **THEN** it reports that the sea is not one body

#### Scenario: The validator catches a missing port site
- **WHEN** the validator checks a world whose island has no shore within 40 tiles of its town center
- **THEN** it reports a missing port site for that town center

#### Scenario: Rival islands pass the checks
- **WHEN** a generated archipelago game at Medium size with 5 islands is created at Hard, where rivals own three of the town centers
- **THEN** every rival's town center passes the start, mine site and port site checks, and the world records an attempt

#### Scenario: Generated maps keep fair starts across 200 seeds
- **WHEN** generated single-island games at Medium size and generated archipelago games at Medium size with 5 islands are created for seeds 0 to 199
- **THEN** every world passed on one of its 8 attempts, and for every town center, the player's and each rival's, the start is fair, a mine site lies at most 10 road tiles from its ring, a port site lies within 40 tiles of its anchor, and the sea is one connected body

#### Scenario: Every size and island count passes
- **WHEN** generated games are created for seeds 0 to 19 at every size, for the single island and for every archipelago island count from 3 to 7
- **THEN** no world falls back to the classic map

#### Scenario: Fewer islands seat fewer rivals
- **WHEN** a generated archipelago game at Medium size with 3 islands is created at Hard
- **THEN** it passes validation on the same attempt as at Easy, has fewer than 3 rivals, and every rival sits on an island other than home

### Requirement: Retries and classic fallback
When a generated map fails, generation SHALL retry with the next attempt, whose noise seed is derived from the player's seed, the layout, the size, the island count and the attempt number. After 8 failed attempts the game SHALL use the classic map of that layout and record the generated settings with no attempt. The world's own seed SHALL stay the player's on every attempt.

#### Scenario: A failing attempt retries with the next one
- **WHEN** the generator's first two attempts for a seed produce terrain that fails a check and the third passes
- **THEN** the world uses the third attempt's terrain and records attempt 2

#### Scenario: Eight failing attempts fall back to the classic map
- **WHEN** all 8 attempts for a generated archipelago game fail a check
- **THEN** the world's terrain is byte-identical to the classic archipelago for the same seed, and it records the generated settings with no attempt

### Requirement: Generated islands carry a climate
Every island of a generated map SHALL get its climate from the climate band rule, as on a classic map, before any later step uses it. The generator itself SHALL NOT decide climates.

#### Scenario: Generated islands carry a climate
- **WHEN** the island list is detected from the generator terrain of a generated archipelago at Medium size with 5 islands for seed 6
- **THEN** every island is temperate when its bounding box's centre lies in the north half of the map and tropical otherwise
