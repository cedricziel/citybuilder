## MODIFIED Requirements

### Requirement: Houses consume food and planks

Every 100 ticks, each operational house with population SHALL consume its needs from its own house stock: 1 food per 2 residents (rounded up), 1 plank for citizen and merchant houses, and 1 bread per 8 residents (rounded up) for merchant houses. A house SHALL keep a stock of each need of its tier, up to its house-stock capacity: twice the house's consumption of that good per interval and at least 2 (`houseStockConsumptions` and `houseStockMinimum` in the game data). When the stock cannot cover the full amount, the house MUST consume what it holds and report that consumption as short. A house SHALL NOT draw from goods buffers.

#### Scenario: Populated house eats food on the consumption interval

- **WHEN** a citizen house with 4 residents holds 4 food and 2 planks, and the consumption interval elapses
- **THEN** it holds 2 food and 1 plank

#### Scenario: Peasants consume no planks

- **WHEN** the consumption interval elapses for a peasant house with 4 residents holding 2 food and 2 planks
- **THEN** it holds no food and 2 planks

#### Scenario: Merchants eat bread

- **WHEN** the consumption interval elapses for a merchant house with 8 residents holding 8 food, 2 planks and 2 bread
- **THEN** it holds 4 food, 1 plank and 1 bread

#### Scenario: Houses leave the stores alone

- **WHEN** the consumption interval elapses for a peasant house with 4 residents holding 2 food, sharing a road with a warehouse holding 10 food
- **THEN** the house holds no food and the warehouse still holds 10

#### Scenario: Unmet consumption reports the need as unmet

- **WHEN** the consumption interval elapses for a peasant house with 4 residents holding 1 food
- **THEN** it holds no food and its food need is unmet

#### Scenario: Empty house consumes nothing

- **WHEN** the consumption interval elapses for a house with zero residents holding 2 food
- **THEN** it still holds 2 food

#### Scenario: House stock capacity follows consumption

- **WHEN** a merchant house has 8 residents
- **THEN** its stock holds up to 8 food, 2 planks and 2 bread
