## Why

After the first hour a town earns more than it can spend. In #765 a small town had about $23,000 at minute 60 and had never paid more than $1,000 for anything. At the same time a growing town runs out of wood at about minute 18 and stays without it. A new island is both: something big to save for, and wood that grows back.

## What Changes

- **Islands to settle.** In a new island game, every island that is not home, the hops island or a rival's belongs to nobody. The player sends settlers there for $10,000, then $15,000 for the next one, and $5,000 more for each one after that.
- **Two more islands** on the archipelago of island games, so every difficulty has at least two to settle. Today Hard has none.
- **Old forest.** On these islands felled trees grow back by themselves. That is the use the player reads before paying.
- **One price, all in.** It pays for the settlers, a ship, 40 wood and 20 planks. The town's own ships and stores are not touched. $1,000 always stays in the till.
- **Nothing is lost.** Until the landing, the player can call the settlers back and gets everything back.
- **The next goal card gets one line** for saving, which turns green when the town can pay. No new card.
- **The landing** is a note. "Watch" shows the town center going up, and then one next step: build a port.
- **Old saves** keep every island they have and see no offer.

The hops island stays free. Taxes stay as they are.

Not in this change: rivals that settle, large houses (release 4), soil and ore per island (#439 M2), generated archipelagos (#440), scenarios and chapters.

## Capabilities

### New Capabilities
- `island-settlement`: islands that belong to nobody, the offer and its price, the voyage, calling back, the landing, old saves, and the sweep that checks the prices.

### Modified Capabilities
- `world-terrain`: island games get two more islands.
- `forestry`: old forest grows back.
- `platform-shells`: the saving line on the goal card, the offer, the voyage, the landing, and the "Ships & islands" list.

## Impact

- **CityCore:** the archipelago's islands, `IslandGame` (three new fields, each with a default), ownership of islands, one command to send and one to call back, a small voyage system, regrowth, and content for the numbers.
- **CityUI:** the goal card's foot, an offer card, two notes, the list. About 35 texts in English and German (`design.md` D11).
- **design/web:** `NextGoalCard`, `SailingNote`, `GameScreen`, and a new `IslandOfferCard`. The ships list has no counterpart today; the PR says so.
- **Saves:** no version bump.
- **Balance:** changes island games only. Checked by a new sweep before any UI is built.
- **Size:** six PRs of about 120 to 300 lines, plus tests.
- **Order:** after the first-hour release, and after `show-the-next-goal` (#759), whose card it extends. Archive after `add-reason-to-sail`.
- **#439 and #440:** need one changed rule each, see `design.md` D3. This change doesn't edit them.
- **Canvas:** [Citybuilder: settle a new island](https://claude.ai/artifact/G479QJNshHdsahE9noG8zF).
