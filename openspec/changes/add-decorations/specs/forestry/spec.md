## ADDED Requirements

### Requirement: Decorated tiles are left alone
A lumberjack hut MUST NOT fell on a tile that holds a decoration, and a forester MUST NOT plant on one. The trees and the open grass in reach SHALL leave such tiles out. A planted decoration tree SHALL NOT count as forest.

#### Scenario: The avenue stays
- **WHEN** a lumberjack hut with four decoration trees and no forest in reach runs for 1000 ticks
- **THEN** the four trees stand and the hut has felled nothing

#### Scenario: A forester works around a garden
- **WHEN** every open grass tile in a forester's reach except one gets a flower bed
- **THEN** the forester reports 1 open tile and plants only there
