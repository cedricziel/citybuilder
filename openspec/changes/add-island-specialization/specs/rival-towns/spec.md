## MODIFIED Requirements

### Requirement: Rivals in archipelago games

A new archipelago game SHALL by default have 1 rival town on Easy, 2 on Normal and 3 on Hard, or one per rival island if there are fewer. The home island SHALL be the one with the map center tile. Rival islands SHALL be all but home and the colony island (`world-terrain`), in descending tile count, ties by lower island ID, for rivals 1, 2 and 3 in that order. Other islands SHALL stay the player's with their town center. A single-island game, or one with rivals disabled, SHALL have none.

#### Scenario: Hard archipelago seats three rivals

- **WHEN** a new archipelago game is created on Hard
- **THEN** it has rivals 1, 2 and 3 on islands 5, 2 and 1, and islands 3 and 4 belong to the player

#### Scenario: Easy archipelago seats one rival

- **WHEN** a new archipelago game is created on Easy
- **THEN** it has one rival, on island 5

#### Scenario: Single island has no rivals

- **WHEN** a new single-island game is created on Hard
- **THEN** it has no rivals

#### Scenario: Rivals turned off

- **WHEN** a new archipelago game is created on Normal with rivals disabled
- **THEN** it has no rivals and the player owns all five islands

#### Scenario: Rival seats unchanged on the five-island map
- **WHEN** archipelago games with seeds 0 to 9 are created at Hard
- **THEN** three rivals are seated, none on the colony island, on the three largest islands other than home

#### Scenario: Too few islands seat fewer rivals
- **WHEN** a Hard archipelago game is generated on terrain with four islands that each hold a town center
- **THEN** two rivals are seated and the colony island stays the player's
