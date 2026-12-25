## MODIFIED Requirements

### Requirement: Road-access marker

The world snapshot SHALL list every building, other than roads, that has no road tile orthogonally adjacent to its footprint. The renderer MUST show the no-road status icon ("Buildings show a status icon while something is wrong") above each listed building, and MUST remove it as soon as a road touches the building. The card of a listed building of the player's that has no other issue MUST name "No road: connect it to a road" as its problem. A road that is connected gets no line.

#### Scenario: Snapshot lists a building without an adjacent road

- **WHEN** a house stands with no road tile next to any of its footprint tiles
- **THEN** the snapshot's set of road-disconnected buildings contains the house

#### Scenario: A touching road clears the snapshot entry

- **WHEN** a road is placed on a tile orthogonally adjacent to that house's footprint and one tick runs
- **THEN** the snapshot's set of road-disconnected buildings no longer contains the house

#### Scenario: Disconnected building sprite carries the no-road marker

- **WHEN** the renderer reconciles a snapshot listing a building as road-disconnected
- **THEN** the building's sprite has a status-icon child textured `status-no-road`

#### Scenario: Inspector reports road access

- **WHEN** the inspector is opened on a building of the player's listed as road-disconnected
- **THEN** its problem is "No road: connect it to a road", also for a warehouse and a building site

#### Scenario: A rival's missing road is not the player's problem

- **WHEN** the inspector is opened on a rival's building listed as road-disconnected
- **THEN** its card shows no road problem

## ADDED Requirements

### Requirement: The coach mark yields to a building's card
On iPhone the first-run coach mark SHALL NOT show while a building's card is open, and SHALL show again when the card closes. Hiding it this way MUST NOT mark it as seen. On iPad it SHALL show as before.

#### Scenario: A card hides the coach mark, and closing it brings the mark back
- **WHEN** the coach mark shows on an iPhone, the player selects a building and then closes its card
- **THEN** the mark is gone while the card is open, the card's buttons are free, and the mark shows again after

#### Scenario: The iPad's coach mark stays beside a card
- **WHEN** the coach mark shows on an iPad and the player selects a building
- **THEN** the mark still shows
