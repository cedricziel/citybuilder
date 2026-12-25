## MODIFIED Requirements

### Requirement: Iron and tools chain

The goods catalog SHALL include `ore`, `charcoal`, `iron` and `tools`. The production catalog MUST contain:

| Building | Inputs | Outputs | Cycle (ticks) |
|---|---|---|---|
| mine | — | 1 ore | 50 |
| charcoal burner | 2 wood | 1 charcoal | 40 |
| smelter | 1 ore, 1 charcoal | 1 iron | 50 |
| toolsmith | 1 iron, 1 planks | 2 tools | 60 |

A producer with several inputs MUST wait until all of them are in its stockpile before a cycle advances.

#### Scenario: Smelter needs both ore and charcoal

- **WHEN** an operational smelter holds 2 ore and no charcoal for 60 ticks
- **THEN** it produces no iron and keeps its ore

#### Scenario: Toolsmith forges tools from iron and planks

- **WHEN** an operational toolsmith holds 1 iron and 1 planks and 60 ticks pass
- **THEN** it holds 2 tools and neither iron nor planks

#### Scenario: A saved town keeps its stores

- **WHEN** a game saved before this change, with a toolsmith halfway through its cycle and goods in its stores and houses, is loaded
- **THEN** every store and house holds what it held, and the toolsmith's cycle ends with 2 tools
