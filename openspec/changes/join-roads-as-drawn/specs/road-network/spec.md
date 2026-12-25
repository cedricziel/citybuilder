## ADDED Requirements

### Requirement: A building uses any road beside it
A building that touches road tiles of more than one road network SHALL be served by a network that leads where the goods, the carrier or the watchman have to go, whatever side of the building it is on. Among several that do, the first tile in the footprint's scan order SHALL be used. A building whose adjacent roads all belong to one network SHALL behave as if it had one road. A building MUST NOT join two road networks: nothing walks through it.

#### Scenario: A dead stub does not cut a producer off
- **WHEN** on a 24 by 12 grass map a sawmill at `(3, 3)` holds 10 wood, a single road tile lies at `(3, 2)`, a road runs from `(3, 5)` to `(16, 5)`, a warehouse stands at `(14, 6)`, and 3,000 ticks run
- **THEN** the warehouse holds 10 planks and the sawmill none, as it does without the tile at `(3, 2)`

#### Scenario: The playtest's sawmill delivers over its joined road
- **WHEN** a sawmill at `(106, 163)` touches the dead road `(105, 160)`, `(105, 161)`, `(105, 162)`, `(106, 162)` on its north side, and at `(108, 164)` a road that reaches the town center at `(118, 174)`, with its gap closed at `(112, 167)` and `(113, 167)`
- **THEN** it has no route-to-storage issue and its planks arrive at the town center

#### Scenario: A building is no bridge
- **WHEN** a farm touches two separate roads and only the first reaches a warehouse
- **THEN** no carrier path runs from the second road to that warehouse
