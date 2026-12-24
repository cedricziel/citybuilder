## MODIFIED Requirements

### Requirement: Placement rejected when island materials are short

`World.canPlace(_:at:)` SHALL reject placement when the building's island cannot supply its `materialCost` from its warehouses and ports. The building's island SHALL be the island of its footprint's first land tile, by `y`, then by `x`, so a port or shipyard whose anchor lies over water still belongs to the island it stands on. The same island SHALL pay for the building and SHALL be the one the placement UI counts. The rejection reason MUST carry the per-good shortfall (the difference between what was needed and what the island has). Buildings with empty `materialCost` MUST skip this check.

#### Scenario: Placement allowed when island has enough materials

- **WHEN** the player attempts to place a sawmill (cost: 4 wood + 1 plank) on an island whose warehouses hold 5 wood + 2 planks
- **THEN** `canPlace` returns `.allowed`

#### Scenario: Placement rejected when island is short

- **WHEN** the player attempts to place a sawmill (cost: 4 wood + 1 plank) on an island whose warehouses hold 2 wood + 1 plank
- **THEN** `canPlace` returns `.rejected(.insufficientMaterials([.wood: 2]))` (the shortfall is 2 wood; planks are sufficient and absent from the shortfall map)

#### Scenario: Free-of-materials building (road) ignores material check

- **WHEN** the player attempts to place a road on an island with zero stocks
- **THEN** `canPlace` does not reject for insufficient materials (it may still reject for terrain or occupancy reasons)

#### Scenario: Materials on a different island do not count

- **WHEN** the player attempts to place a sawmill on Island #2 while Island #1 holds 10 wood and Island #2 holds 0 wood
- **THEN** `canPlace` returns `.rejected(.insufficientMaterials([.wood: 4]))`

#### Scenario: A port with its corner over water is built from its island

- **WHEN** the player places a port whose anchor tile is water and whose other column is grass on an island that holds 8 wood and 6 planks
- **THEN** the placement is allowed and the island's 8 wood and 6 planks are gone

#### Scenario: A port with its corner over water names what is missing

- **WHEN** the same port is placed on an island that holds 8 wood and 4 planks
- **THEN** `canPlace` returns `.rejected(.insufficientMaterials([.planks: 2]))`

#### Scenario: The ghost counts the same island

- **WHEN** a port ghost stands with its anchor over water beside an island that holds 8 wood and 6 planks
- **THEN** the placement bar shows no missing goods
