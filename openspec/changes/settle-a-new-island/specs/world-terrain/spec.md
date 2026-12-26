## MODIFIED Requirements

### Requirement: Island games
A world SHALL carry a persisted flag that says whether it is an **island game**. Only a new sandbox game on the archipelago layout SHALL be one, and only when the caller asks for it. Single-island games, scenarios, campaign chapters and saves without the flag SHALL NOT be island games, and SHALL play exactly as before. In an island game the caller MAY also ask for islands to settle. Only then SHALL the generator add the two islands of "Two more islands to settle"; the flag SHALL NOT change the terrain otherwise.

#### Scenario: Other games are not island games
- **WHEN** a single-island game, the Island Rivalry scenario and a campaign chapter are created
- **THEN** none of them is an island game

#### Scenario: The classic archipelago is unchanged
- **WHEN** archipelago games with seeds 0 to 9 are created without asking for an island game
- **THEN** each world is equal to the one the build before this change creates

#### Scenario: An island game without islands to settle is unchanged
- **WHEN** island games with seeds 0 to 9 are created without asking for islands to settle
- **THEN** each world is equal to the one the build before this change creates

## ADDED Requirements

### Requirement: Two more islands to settle
An island game with islands to settle SHALL have two more islands than the classic archipelago, west and east of the home island. Each SHALL be larger than the colony island and smaller than every island a rival takes on Hard. The terrain of the other islands, their town centers, the colony island and the rivals' seats SHALL be the same as without them.

#### Scenario: Nothing else moves
- **WHEN** island games with seeds 0 to 49 are created at every difficulty, with and without islands to settle
- **THEN** home, colony island, rivals' islands and all their town centers are the same in both, and only water tiles differ

#### Scenario: Every difficulty has islands to settle
- **WHEN** island games with seeds 0 to 49 are created with islands to settle
- **THEN** Easy has 4, Normal 3 and Hard 2 of them

#### Scenario: Each can be reached and used
- **WHEN** such a game is created on Hard with seeds 0 to 49
- **THEN** a sea path leads from home to both islands, and each has a fair start and a port site at most 10 road tiles from its town center site
