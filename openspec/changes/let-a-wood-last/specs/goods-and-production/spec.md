## MODIFIED Requirements

### Requirement: Producer behavior
Each producer building SHALL declare its input goods (zero or more), output goods (at least one), and production duration in ticks. Production MUST consume declared inputs from local stockpile and emit declared outputs to local stockpile. A lumberjack hut harvests forest within 2 tiles (Chebyshev distance) of its footprint and clears one such forest tile per cycle, scanning in row-major order. A lumberjack's cycle SHALL take 80 ticks and give 2 wood.

#### Scenario: Lumberjack produces wood without inputs
- **WHEN** a lumberjack hut is operational and adjacent to a forest tile
- **THEN** every production duration it adds two wood to its local output stockpile and clears one forest tile

#### Scenario: Lumberjack harvests forest two tiles away
- **WHEN** a lumberjack hut is operational, no forest touches its footprint, and a forest tile lies two tiles from its footprint
- **THEN** it keeps producing wood and clears that forest tile

#### Scenario: Lumberjack stalls once its catchment is cleared
- **WHEN** no forest tile lies within 2 tiles of an operational lumberjack hut's footprint
- **THEN** the lumberjack produces no wood

#### Scenario: Sawmill consumes wood to produce planks
- **WHEN** a sawmill is operational and has at least one wood in its input stockpile
- **THEN** every production duration it consumes one wood and produces one plank

#### Scenario: Sawmill stalls without inputs
- **WHEN** a sawmill has zero wood in its input stockpile
- **THEN** no plank is produced this tick and no input is consumed

#### Scenario: Eleven trees last a lone lumberjack a minute and a half
- **WHEN** a lumberjack hut with 11 trees in reach works without a forester and its wood is carried off
- **THEN** it has a tree in reach for at least 850 ticks, and has cut 22 wood when the last is gone

#### Scenario: A town saved in mid-cycle goes on
- **WHEN** a town is saved with a lumberjack 20 ticks into its cycle, and loaded
- **THEN** its trees are as they were, and the lumberjack adds 2 wood 60 ticks later

### Requirement: Local stockpile capacity
Every producer SHALL have a finite per-good input and output stockpile capacity. Production MUST halt when the output stockpile is full. Carriers MUST pull from output stockpiles to free capacity.

#### Scenario: Full output stockpile halts production
- **WHEN** a lumberjack's wood output stockpile is at capacity
- **THEN** production pauses until carriers reduce the stockpile

#### Scenario: A lumberjack with room for one wood waits
- **WHEN** a lumberjack's store holds 15 of 16 wood
- **THEN** it fells no tree and its production is stalled

#### Scenario: A lumberjack with room for one wood says its store is full
- **WHEN** a lumberjack on a road to a warehouse has room for only one wood
- **THEN** its building issue is that its wood is stuck
