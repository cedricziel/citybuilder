## Why

A town cannot keep its merchants (#598, #223). One merchant house uses a tool and two loaves every 100 ticks, and a toolsmith makes one tool in 60. So 40 merchants, five houses, need 35 buildings behind them, and towns that get there lose their merchants again. Losing them feels like a punishment.

Tools and bread hold a town back together. When only one is made easier, the shortage mostly moves to the other.

## What Changes

- **A toolsmith makes 2 tools a cycle** instead of 1, from the same iron and planks.
- **A merchant house eats 1 bread per 8 residents** instead of 1 per 4, so a full house eats one loaf.
- **The Renaissance import of an island game is 10 units a season** instead of 7. With enough tools and bread the luxury is the only limit for a player who never sails, and at 7 a town can stop at 39 merchants for good, one short of steam power.

- **The Printing Press costs 9,000 knowledge** instead of 4,500 (#622). The first merchant and the Renaissance came within a year of each other, so a town entered the new age before it could keep its merchants.

The first two hold in every game and for rivals too. The price holds in every game for the player; rivals do no research.

Out of scope: warning before a good runs out (#295).

## Capabilities

### New Capabilities
- (none)

### Modified Capabilities
- `goods-and-production`: the toolsmith's recipe.
- `population-and-needs`: how much bread merchants eat.
- `research`: what the Printing Press costs.

The import's number belongs to `add-reason-to-sail`, which is not archived yet, so its `town-market` text is changed there. `visible-distribution` holds the current text for house stocks and is changed the same way.

## Impact

- **Game data:** `core.yaml` (toolsmith), `ages.yaml` (import, Printing Press).
- **CityCore:** `HousePopulation.amount(of:residents:)`.
- **CityUI:** no new text. The recipe line and the market read the numbers from the data.
- **Saves:** nothing is migrated. A running town keeps what its stores and houses hold and plays on with the new numbers (D4).
