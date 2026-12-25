## Context

The import sells 3 units a season before the Renaissance, 10 in it and 24 from the Industrial age on. The limits are that high so that a player without a ship is never stuck: steam power asks for 40 merchants at one moment, and electricity for 60.

All numbers below are measured with the toolsmith, the bread and the import of `steady-the-merchants` (#626).

## Decisions

### D1. The delivery is smaller than the import

It brings 3 units a season before the Renaissance and 7 from then on. It does not follow the import up to 10, because at 10 a player without a ship does as well as one who sails.

Average merchants from year 6 to 8, Normal, one scripted player each. "Normal games" are seeds 0 to 9 over eight years. In "only beer is short", food, planks, bread, tools and cloth are always in store, seeds 0 to 4. The delivery of 7 is measured as built. "About" marks an estimate from before, by a player who buys at most that much by hand each season; for 7 it was a little too low (26.8 and 35.0):

| How the town gets its beer | Normal games | Only beer is short |
|---|---|---|
| **Delivery of 7, no ship** | **27.3** | **41.3** |
| Delivery of 8, no ship | about 29 | about 40 |
| Delivery of 10, no ship | about 32 | about 46 |
| Delivery of 12, no ship | not measured | about 55 |
| **Ship, nothing bought** | **30.7** | **57.9** |
| Ship and a delivery of 7 | 35.2 | 93.8 |
| Ship and a delivery of 10 | about 37 | about 104 |
| By hand, everything the market has, every other season, no ship | 27.3 | not measured |
| By hand, everything the market has, every season, no ship | 39.2 | 98.9 |

- **7 stays below a ship in both.** In normal games the ship is ahead by 12% on average and on 7 of 10 seeds. When only beer is short, it is ahead by 40%, and on all five seeds.
- **8 is almost level** with a ship in normal games (about 6% behind), and **10 passes it**. The player would have no reason to sail.
- A ship and the delivery together bring more than either alone, so a sailor is glad of it too.

A player who buys everything by hand every season still has more merchants than one who only sails. That is the import's job and was so before. The delivery must not do that work for them.

How many of the ten normal games reach what research asks for within eight years:

| How the town gets its beer | 40 merchants, steam power | 60 merchants, electricity |
|---|---|---|
| Delivery of 7, no ship | 9 | 5 |
| Ship, nothing bought | 9 | 5 |
| Ship and a delivery of 7 | 10 | 10 |
| By hand, every season, no ship | 10 | 9 |

**What a player without a ship should expect:** a quarter of about 27 merchants that runs by itself, and about 41 when nothing else runs short. For steam power, some players buy the other 3 of the Renaissance by hand for a while. For electricity most do, with 17 a season left to buy, or they sail.

### D2. When it buys

Once a season, on the first tick, right after the limits reset. One purchase a season is easy to explain and to see in the statistics. A delivery that is short is not made up later in the season; the player can still buy by hand.

Switching it on buys at once, for the season that is running, under the same rules. Otherwise the player would switch it on and see nothing for up to a minute. Switching it off and on again gains nothing, because the season's limit and the stock rule hold.

### D3. What stops it

The delivery buys the least of these, and says in the market section which one was the reason:

| Reason | Rule | Text |
|---|---|---|
| The stores hold enough | It fills up to its amount, counted over the home island's stores | "The stores had enough." |
| The treasury | It never goes below $500 after the purchase | "The treasury stays above $500." |
| The season's limit | What the player bought by hand counts | "The market had no more this season." |

- **A short delivery buys what it can.** With money or import for only part of it, that part comes: two beer are better than none, and the line says why it was not more.
- **Room is never the reason.** Each good has its own room in a store, and the town center alone holds 40 of it. Whoever holds less than 7 has room for the rest.
- **The gold floor is fixed.** $500 is a little more than two deliveries of 7 ($224 each). A floor that the player sets is one more control for a case that is rare: the scripted buyer has more than $6,000 from minute 16 on.
- **The market has none** when the player bought the limit by hand before switching it on, or when the good is not sold. In other games there is no import, so there is no switch.
- **No banner and no sound.** A short delivery is nothing to act on at once. The house that loses its merchants already says what it lacks.

### D4. One delivery, at home

It delivers to the town center of the home island, as a purchase there does. There is no choice of town: the import is for the island where the crop does not grow. If that town center is gone, nothing is bought, and the switch keeps its setting.

### D5. Saves and undo

`IslandGame` gets one optional field, the report of the last delivery: how much came and what kept it short. It is empty while the delivery is off, and in a save that has no such field. An older build ignores it, and the delivery is then off. The command runs at a tick boundary like every other, so a replay gives the same world. The undo pill does not cover it; the switch itself is the way back.

### D6. The control

Option A of the [canvas](https://claude.ai/artifact/Qcx3pKf1ugcuaj1adRJUfp): a switch right under the beer row, with one line under its name for the amount or the reason. A fifth button in the row (B) had no room for the reason, and a card above the market (C) pushed the market down for players who never use it.

- **iPhone:** name and reason on the left, the switch on the right. The whole row is the target.
- **iPad and Mac:** the callout is 220 points wide, so the reason takes the full width under the name and the switch.
- **Apple TV:** the whole row takes the focus, lies between the beer's buttons and Less, and grows with it. The reason is at least 27 points high, so it reads from the sofa.

## Risks / Trade-offs

- **[A player thinks the delivery is all the market sells]** → The row still shows what is left to buy this season, next to the buttons.
- **[The delivery is too small to notice]** 7 beer a season keep three to four houses, and 40 merchants open steam power. → The amount stands on each age in `packs/ages.yaml` and can change without code, but 8 is already almost level with a ship (D1).
- **[A change to the balance closes the gap]** In normal games the ship is only 12% ahead, and one seed can go either way. → The gate uses towns where only beer is short, because there the gap is clear.
