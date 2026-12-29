## ADDED Requirements

### Requirement: Saves with and without decorations
A save from before decorations SHALL load with none. The save version SHALL stay as it is. A town without decorations SHALL be saved without any mention of them. Each decoration SHALL be saved by its kind and its tile, in row order, and nothing that follows from these SHALL be saved. A save with a decoration outside the map SHALL be refused like one with such a building.

#### Scenario: An old town
- **WHEN** a save from before this change is loaded and saved again
- **THEN** it holds no decorations, and the file has no key for them

#### Scenario: Everything is back
- **WHEN** a town with each of the eight pieces and a lamp on paving is saved and loaded
- **THEN** the loaded world is equal, and its taken tiles are too

#### Scenario: A large garden is small
- **WHEN** a town gets 500 decorations
- **THEN** its save grows by less than 10 KB

#### Scenario: Outside the map
- **WHEN** a save names a tree outside the map
- **THEN** loading fails the integrity check
