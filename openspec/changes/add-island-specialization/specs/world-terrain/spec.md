## MODIFIED Requirements

### Requirement: Climate band metadata

Each `Island` SHALL carry a climate band, `temperate` or `tropical`, derived deterministically at world generation, `Codable` and persisted. An island whose bounding-box centre row lies above the map's middle row SHALL be `temperate`, otherwise `tropical`, except the home and colony islands of an archipelago game. Climate SHALL decide which gardens can grow on an island whose profile does not let every garden grow, and SHALL set its base soil yields.

#### Scenario: Every island has a climate
- **WHEN** the island list is queried
- **THEN** every `Island` entry has a non-nil `climate` value drawn from the declared enum

#### Scenario: Climate persists across save/load
- **WHEN** a world is saved and loaded
- **THEN** every island's `climate` value in the loaded world equals the value in the saved world

#### Scenario: Single-island climate keeps the default rule
- **WHEN** a single-island game is created with the Northern European culture and another with the Middle Eastern culture
- **THEN** their islands have the same climate, the one the default rule gives

## ADDED Requirements

### Requirement: Island resource profile
Every `Island` SHALL carry a resource profile, fixed at world generation and persisted with the world: whether its gardens grow only in their own climate or every garden grows, a whole-percent soil yield for each of field, grain and pasture, whether it has ore, and a forest richness. In a single-island game the island SHALL get the complete profile: every garden grows, all yields 100%, ore present. Making profiles SHALL NOT change terrain or draw from the world's random number generator.

#### Scenario: Single-island profile is complete
- **WHEN** a single-island game is created
- **THEN** its island's profile has field, grain and pasture at 100%, lets every garden grow and has ore

#### Scenario: Profiles are deterministic per seed
- **WHEN** two archipelago games are created with seed 7 and the same culture
- **THEN** every island's profile in the first equals the profile of the island with the same ID in the second

#### Scenario: Profiles leave terrain and random draws alone
- **WHEN** an archipelago game is created with seed 3 by this build and its terrain, town centers and random number generator state are compared with a game whose profiles are not assigned
- **THEN** they are identical

### Requirement: Garden climates
The hop garden SHALL need a temperate island; the vineyard, tea garden and coffee grove SHALL need a tropical one. A garden SHALL yield 100% on an island of its climate, or on any island whose profile lets every garden grow, and 0% elsewhere. In an archipelago game every island's gardens SHALL grow only in their own climate.

#### Scenario: Gardens grow only in their climate
- **WHEN** the yield of a hop garden and of a vineyard is read on a temperate island of an archipelago game
- **THEN** the hop garden yields 100% and the vineyard 0%

### Requirement: Home and colony islands
In an archipelago game the **colony island** SHALL be the smallest island other than home that holds a town center at world generation, ties broken by the lower `IslandID`. The colony island's climate SHALL be the one the player's culture's garden needs, and the home island's climate SHALL be the other one. Neither choice SHALL depend on the difficulty or on whether rivals are enabled. Both rules SHALL apply to every archipelago, whatever made its terrain.

#### Scenario: Home cannot grow the player's luxury
- **WHEN** archipelago games with seeds 0 to 49 are created for each of the four cultures
- **THEN** the culture's garden yields 0% on the home island

#### Scenario: The colony can grow the player's luxury
- **WHEN** archipelago games with seeds 0 to 49 are created for each of the four cultures
- **THEN** a colony island exists and the culture's garden yields 100% on it

#### Scenario: Northern European home is tropical
- **WHEN** an archipelago game is created with seed 0 and the Northern European culture
- **THEN** the home island is tropical and the colony island, the smallest island, is temperate

#### Scenario: Colony does not depend on difficulty
- **WHEN** archipelago games with seed 5 are created at Easy, Normal and Hard
- **THEN** the colony island has the same ID and profile in all three

### Requirement: Soil yields
The farm SHALL be the field crop, the grain farm the grain crop and the sheep farm the pasture crop. In an archipelago game the home island SHALL yield 100% for all three. Every other island SHALL yield 100% for field, and for grain and pasture 125% each when temperate and 75% each when tropical, plus a seeded offset of −25, 0 or +25 points each. The offsets SHALL depend only on the seed, the island's ID and the crop family. These numbers SHALL be content.

#### Scenario: Field yield is the same everywhere
- **WHEN** archipelago games with seeds 0 to 49 are created for every culture
- **THEN** every island's field yield is 100%

#### Scenario: Soil stays within its range
- **WHEN** archipelago games with seeds 0 to 49 are created
- **THEN** every island other than home has grain and pasture yields between 50% and 150%, in steps of 25 points from its climate's value

#### Scenario: Home keeps food, grain and pasture
- **WHEN** archipelago games with seeds 0 to 49 are created for each of the four cultures
- **THEN** the home island's field, grain and pasture yields are 100% and it has ore

### Requirement: Ore and forest richness
In an archipelago game the home and colony islands SHALL have ore, and every other island SHALL have it on a 50% draw that depends only on the seed and the island's ID. Forest richness SHALL be rich when at least 18% of the island's tiles are forest at world generation, fair when at least 10%, and sparse otherwise. These numbers SHALL be content. Whether a square is a mine site (see Requirement: Starter mine site) SHALL be judged by its ground alone, never by ore.

#### Scenario: Forest richness follows the forest share
- **WHEN** an island of 200 tiles with 36 forest tiles, one with 20 and one with 19 receive their profiles
- **THEN** they are rich, fair and sparse

#### Scenario: An island without ore still has its rock

- **WHEN** archipelago games are created for seeds 0 to 49 and some of their islands have no ore
- **THEN** every town center still has a mine site by its ground, and the terrain equals that of the same game with ore everywhere
