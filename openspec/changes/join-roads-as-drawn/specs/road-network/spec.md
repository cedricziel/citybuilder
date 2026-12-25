## ADDED Requirements

### Requirement: A building uses any road beside it
A building that touches road tiles of more than one road network SHALL be served by a network that leads where the goods, the carrier or the watchman have to go, whatever side of the building it is on. Among several that do, the first tile in the footprint's scan order SHALL be used. A building whose adjacent roads all belong to one network SHALL behave as if it had one road. A building MUST NOT join two road networks: nothing walks through it.

#### Scenario: A dead stub does not cut a producer off
- **WHEN** a sawmill holding 10 wood touches a one-tile road on its north side and, on its south side, a road that reaches a warehouse
- **THEN** its planks arrive at the warehouse as they do without the one-tile road

#### Scenario: A building is no bridge
- **WHEN** a farm touches two separate roads and only the first reaches a warehouse
- **THEN** no carrier path runs from the second road to that warehouse
