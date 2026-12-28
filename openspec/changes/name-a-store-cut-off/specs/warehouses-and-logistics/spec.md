## ADDED Requirements

### Requirement: A store or marketplace reports a road that serves nothing

An operational warehouse, granary or marketplace of the player's SHALL report "no road" while no road is beside it. A warehouse or granary SHALL report that its road doesn't reach the rest of the town while its road networks hold no town center, marketplace or port of the player's. A rival's buildings SHALL report nothing.

#### Scenario: A store cut off from the town

- **WHEN** a warehouse's road holds only farms and other warehouses
- **THEN** the warehouse reports that its road doesn't reach the rest of the town

#### Scenario: A colony without a town center

- **WHEN** a warehouse on a colony shares a road with the colony's port
- **THEN** the warehouse reports nothing

### Requirement: A marketplace reports that nothing can stock it

A marketplace of the player's SHALL report that its road reaches nothing to stock it while its road networks hold no store its restock carriers accept and no workshop making a good that houses need. Another marketplace counts only with goods to spare.

#### Scenario: A marketplace agrees with its carriers

- **WHEN** a marketplace with a hungry house shares its road with a source holding food
- **THEN** it reports nothing exactly when its restock carriers take from that source
