## Context

A merchant house of 8 uses 4 food, 1 plank, 2 bread, 1 tool, 1 cloth and 1 luxury every 100 ticks. 40 merchants at once, which steam power asks for, are 5 houses. At full speed and with no time lost on the road they need 3 toolsmiths, 3 smelters, 3 mines, 2 charcoal burners, 5 bakeries, 4 windmills, 8 grain farms, 3 weavers and 4 sheep farms.

All numbers below come from throwaway runs of the scripted player. One game varies a lot, so only averages over seeds say something.

## Goals / Non-Goals

**Goals:** a town that reaches its merchants can keep them; the Renaissance comes no earlier than today; nobody gets stuck in an island game, and a ship is still worth having.

**Non-Goals:** the Renaissance's own timing (#622), new warnings (#295), and prices.

## Decisions

### D1. Tools and bread together

Island games on Normal, seeds 0 to 4, average merchants from year 6 to 8:

| Change | Player who sails | Player who only buys |
|---|---|---|
| Today | 26.6 | 26.8 |
| Charcoal from 1 wood instead of 2 | 25.8 | 23.6 |
| Bakery makes 2 bread | 24.4 | 27.9 |
| Toolsmith makes 2 tools | 35.0 | 31.0 |
| Toolsmith makes 2 tools, bakery makes 2 bread | 38.7 | 42.9 |
| The same, and charcoal from 1 wood | 41.1 | 41.2 |

With more tools the town runs short of bread, and with more bread it runs short of tools. Cheaper charcoal adds little, so it stays.

**Tools:** the toolsmith's recipe, because a house already uses the smallest amount there is, one tool.
**Bread:** the house eats less, instead of the bakery making more. Both halve the bakeries a merchant house needs. Eating less leaves what bread earns at the market as it is, and bread now follows the same rule as tools, cloth and the luxury: one per eight residents.

### D2. The other games keep their pace

Careful order, market on, seeds 0 to 9 on both layouts, so 20 games per difficulty, over 20 years. Medians in years:

| | Easy, before and after | Normal, before and after | Hard, before and after |
|---|---|---|---|
| First merchant | 3.6 and 3.6 | 4.2 and 4.2 | 4.9 and 4.9 |
| Renaissance | 4.2 and 4.2 | 5.2 and 5.2 | 6.2 and 6.2 |
| Games that reach it | 19 and 19 | 18 and 18 | 20 and 20 |
| Share of years 8 to 10 with 20 merchants | 49% and 89% | 49% and 81% | 58% and 98% |
| Bankrupt | 0 and 0 | 0 and 0 | 0 and 0 |

Research sets the pace, and it doesn't change. What changes is that a town keeps its merchants.

### D3. Selling tools doesn't become the best business

What a chain earns per building and season when it sells 20 units, the market's limit. Workshops run at full speed, upkeep is paid, and wood comes from foresters:

| Good | Town market | At the base price, as a caravan pays |
|---|---|---|
| Tools, before | $9 | $30 |
| **Tools, after** | **$30** | **$71** |
| Beer, or another culture's luxury | $32 | $69 |
| Food | $30 | $60 |
| Cloth | $28 | $60 |
| Bread | $15 | $36 |

So tools join the best goods and don't pass them by much. An order from the crown pays 135% for tools, about $100 a building, against $78 for food at 130%. The crown asks for at most 24 tools at a time, and only every few seasons. While a town still has wild forest and needs no foresters, wood earns $40 a building at the market and tools $42.

No price or reward changes.

### D4. Saved games

A save holds stores, house stocks and a workshop's progress, and no recipes. A running town loads with everything it had, and its toolsmiths finish the cycle they are in with 2 tools. A house can hold more bread than its new limit of 2; it eats that up and is not topped up before. Nothing is migrated.

### D5. The import in the Renaissance

With D1 a player who never sails is limited by the luxury alone. At 7 a season that keeps two or three merchant houses. On seed 0 the town had 39 merchants at most in 15 years, and steam power asks for 40.

The rule for the number: the smallest at which such a player has 40 merchants on all ten seeds by minute 30, and at which one unit less still leaves nobody stuck. Normal, seeds 0 to 9, up to 15 years:

| Import a season | Has 40 merchants | Latest seed, minute |
|---|---|---|
| 7 | not on seed 0 | never |
| 8 | 10 of 10 | 37 (two seeds) |
| 9 | 10 of 10 | 37 (one seed) |
| **10** | **10 of 10** | **26** |
| 12 | 10 of 10 | 23 |

**Since the Printing Press costs 9,000 (D7), the rule is minute 40.** The Renaissance opens later for everyone, and the larger import with it. A player who never sails still gets 40 merchants on all ten seeds, the slowest at minute 37. That is accepted: the player gets there, and sailing should be the quicker way. The minutes in the table are from before.

So it is 10. The average merchants from year 6 to 8 are then 38.4 with a ship and 39.2 without, against 23.2 and 24.3 before. A ship brings no more merchants than buying does. What it brings is the luxury itself: it is what holds back 0 to 37% of the waiting houses with a ship and 59 to 100% without, and nobody has to buy it by hand.

### D6. Easy and Hard, rivals, solvency and orders

Island games with the final numbers, seeds 0 to 9, 15 years. The gates stay on Normal; Easy and Hard are a report.

| | Easy | Normal | Hard |
|---|---|---|---|
| Reaches the Renaissance, both players | 10 of 10 | 10 of 10 | 10 of 10 |
| Has 40 merchants, player who only buys | 10 | 10 | 9 |
| Has 40 merchants, player who sails | 10 | 10 | 10 |
| Has 60 merchants, sails and only buys | 9 and 9 | 10 and 10 | 9 and 8 |
| Average merchants years 6 to 8, sails and only buys | 30.8 and 31.0 | 38.4 and 39.2 | 33.0 and 20.6 |
| The same before the change | 20.1 and 24.4 | 23.2 and 24.3 | 20.2 and 15.2 |
| Bankrupt | 0 | 0 | 0 |

On Hard one player who never sails still doesn't get 40 merchants in 15 years. Before the change it was seed 8, now it is seed 3.

The island gates, the rival sweep, the order kit and the solvency sweep all pass unchanged.

### D7. The Printing Press costs 9,000

The Renaissance came about a year after the first merchant, before a town could keep its merchants (#622). Its price is the one lever that moves it without touching anything else. Median year of 20 scripted games on each difficulty, measured together with "rock is kept for mines" (#492):

| Printing Press | Easy | Normal | Hard |
|---|---|---|---|
| 4,500 | 4.3 | 5.35 | 6.3 |
| **9,000** | **5.4** | **6.45** | **7.6** |

- **First merchants come when they did** (Normal year 4.0), so a town has two and a half years with them instead of one.
- **Nobody goes bankrupt**, and every game but one on Normal still reaches the Renaissance. That one is there at 4,500 too.
- **The limit was year 8 on Hard.** Above it, 7,500 would have been the price.
- **Sailing pays now.** In island games the import stays at 3 until the Renaissance. In years 6 to 8 the scripted sailor has 35 merchants on average and the player who only buys 25 (seeds 0 to 4). At 4,500 it was 39 against 37.

The price is that the time before the Renaissance can feel quiet. The playtest asks about it.

## Risks / Trade-offs

- **[Rivals grow too]** They use the same recipe and eat the same bread. → The rival sweep passes (D6).
- **[More merchants pay more tax]** A town holds more merchants, so it has more money. Money was already plentiful at this point of the game.
