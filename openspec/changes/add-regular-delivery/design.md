## Context

The import sells 3 units a season before the Renaissance, 7 in it and 24 from the Industrial age on. The limits are that high so that a player without a ship is never stuck: steam power asks for 40 merchants at one moment, and electricity for 60.

## Decisions

### D1. The delivery is smaller than the import

What each way brings when beer is the only limit (food, planks, bread, tools and cloth always in store; seeds 0 to 4, Normal, average merchants from year 6 to 8):

| How the town gets its beer | No ship | With a ship and two gardens |
|---|---|---|
| Nothing bought | not measured | 58 |
| Delivery of 7 | **35** | **93** |
| Delivery of 12 | 54 | not measured |
| By hand, everything the market has, every other season | 56 | not measured |
| Everything the market has, every season | 98 | 145 |

- A delivery of 24 would bring 98 merchants without a ship, more than a ship alone brings (58). Buying would be the better way.
- A delivery of 12 is level with a ship alone. The player would have no reason to sail.
- A delivery of 7 stays clearly below a ship (35 against 58). Together they bring 93, so the delivery does not replace the ship, and a sailor is glad of it too.

**In normal games the difference does not show yet.** There tools and bread hold most towns back before beer does (#598). Normal, seeds 0 to 9, eight years, one scripted player each:

| How the town gets its beer | Merchants, years 6 to 8 | Reaches 40 | Reaches 60 | Beer bought in eight years |
|---|---|---|---|---|
| Delivery of 7, no ship | 21.5 | 9 of 10 | 2 of 10 | 92 |
| By hand, every other season, no ship | 22.0 | 9 of 10 | 6 of 10 | 114 |
| By hand, every season, no ship | 24.3 | 10 of 10 | 9 of 10 | 311 |
| Ship, nothing bought | 21.8 | 10 of 10 | 5 of 10 | 0 |

The averages are level: a delivery alone feeds today's town as well as a ship alone does. What a ship does change here is the way to 60 merchants, which electricity asks for. So the promise "sailing is the better way" holds for a town that has its tools and bread, and players will feel it once #598 is solved. The delivery is not what hides it: buying by hand is level with a ship too.

7 is also the whole import of the Renaissance, and 3 the whole import before it. So the delivery ends the tapping completely up to the Industrial age. After that a player who wants more buys by hand or sails.

**What a player without a ship should expect:** a small quarter of about 20 merchants that runs by itself, and up to 35 when tools and bread never run short. Steam power (40 merchants at one moment) came within reach in 9 of 10 normal games on the delivery alone. The tenth (seed 5) stopped at 37 and needs some beer bought by hand. Electricity (60) came in only 2 of 10, so there the player buys by hand for a while, or sails. The town falls back to the small quarter afterwards. A large quarter that stays needs a ship.

### D2. When it buys

Once a season, on the first tick, right after the limits reset. One purchase a season is easy to explain and to see in the statistics. A delivery that is short is not made up later in the season; the player can still buy by hand.

Switching it on buys at once, for the season that is running, under the same rules. Otherwise the player would switch it on and see nothing for up to a minute. Switching it off and on again gains nothing, because the season's limit and the stock rule hold.

### D3. What stops it

The delivery buys the least of these, and says in the market section which one was the reason:

| Reason | Rule | Text |
|---|---|---|
| The stores hold enough | It fills up to its amount, counted over the home island's stores | "The stores had enough." |
| No room | As for a purchase by hand | "The stores had no room." |
| The treasury | It never goes below $500 after the purchase | "The treasury stays above $500." |
| The season's limit | What the player bought by hand counts | "The market had no more this season." |

- **The gold floor is fixed.** $500 is a little more than two deliveries of 7 ($224 each). A floor that the player sets is one more control for a case that is rare: the scripted buyer has more than $6,000 from minute 16 on.
- **The market has none** when the player bought the limit by hand before switching it on, or when the good is not sold. In other games there is no import, so there is no switch.
- **No banner and no sound.** A short delivery is nothing to act on at once. The house that loses its merchants already says what it lacks.

### D4. One delivery, at home

It delivers to the town center of the home island, as a purchase there does. There is no choice of town: the import is for the island where the crop does not grow. If that town center is gone, nothing is bought, and the switch keeps its setting.

### D5. Saves and undo

`IslandGame` gets `hasRegularDelivery`, false when a save has no such field. An older build ignores it, and the delivery is then off. The command runs at a tick boundary like every other, so a replay gives the same world. The undo pill does not cover it; the switch itself is the way back.

### D6. The control

Option A of the [canvas](https://claude.ai/artifact/Qcx3pKf1ugcuaj1adRJUfp): a switch right under the beer row, with one line under its name for the amount or the reason. A fifth button in the row (B) had no room for the reason, and a card above the market (C) pushed the market down for players who never use it.

- **iPhone:** name and reason on the left, the switch on the right. The whole row is the target.
- **iPad and Mac:** the callout is 220 points wide, so the reason takes the full width under the name and the switch.
- **Apple TV:** the whole row takes the focus, lies between the beer's buttons and Less, and grows with it. The reason is at least 27 points high, so it reads from the sofa.

## Risks / Trade-offs

- **[A player thinks the delivery is all the market sells]** → The row still shows what is left to buy this season, next to the buttons.
- **[The delivery is too small to notice]** 35 merchants are four to five houses, and 40 open steam power. → The number stands on each age in `packs/ages.yaml`; 9 or 10 can be tried without code. 12 is the upper bound (D1).
- **[Tools and bread hide all of this]** In normal games they hold a town back before beer does ([#598](https://github.com/cedricziel/citybuilder/issues/598)). When that is solved, the table in D1 is what players feel, so the gate below uses such a town.

## Open Questions

- Whether the amount of 7 should be tried at 9 or 10 in the same sweep before it ships.
