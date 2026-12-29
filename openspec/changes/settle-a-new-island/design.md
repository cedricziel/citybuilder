## Context

The archipelago of today is five fixed islands on 300 × 300 tiles. Home is the largest. The smallest other one grows the hops and belongs to the player at every difficulty. Rivals take the largest of the rest: one on Easy, two on Normal, three on Hard. `World.owner(ofIsland:)` gives every other island to the player, with a finished town center and starter goods.

|                                           | Easy | Normal | Hard |
| ----------------------------------------- | ---- | ------ | ---- |
| Free islands besides home and hops, today | 2    | 1      | 0    |
| To settle, with two more islands          | 4    | 3      | 2    |

## Goals / Non-Goals

**Goals:** every difficulty has something big to save for within the first hour; the player knows what the island is good for before paying; paying can never lead to bankruptcy.

**Non-Goals:** using up a fast-growing town's money (large houses do that, in release 4); a race for islands; a colony that lives on its own.

## Decisions

### D1: Where the islands come from

|               | Wait for generated archipelagos (#440 M2)                                                                                         | **Two more islands on today's map (chosen)**                            |
| ------------- | --------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------- |
| Cost          | About no work here, but it needs #440 M1 and #439 M1 first                                                                        | About 60 lines in `WorldLayout` and new test hashes for island games    |
| When          | After both of those                                                                                                               | First PR of this change                                                 |
| Hard          | Still nothing to settle: its seat rule is `min(rivals, islands − 2)`, which leaves home and hops with the default of five islands | 2 to settle                                                             |
| Rivals' seats | Fewer rivals or more islands would be needed                                                                                      | Unchanged: the new islands are smaller than the three that rivals take  |
| Hops island   | Unchanged                                                                                                                         | Unchanged: the new islands are larger than it, so it stays the smallest |
| Later         | —                                                                                                                                 | The two islands go when generated maps come, the rules stay             |

One new island would be enough for Hard's first purchase, but not for the second. Fewer rivals on Hard was the third way. It takes something away from Hard, so it is rejected.

The new islands lie west and east of home, where the map is open water: centre (44, 146) and (257, 146), radii 30 × 28. With seeds 0 to 49 at every difficulty, home, hops island, rivals' seats and every town center stay where they are, and only water tiles change. The new islands start farther north than the two southern ones, and islands are numbered row by row. So in a game with islands to settle, the two southern islands are numbers 6 and 7 instead of 4 and 5. Their names come from the number, so they, and a rival town on one of them, have other names than on the same seed without islands to settle. All seven names stay different. No save is affected, because a save keeps its numbers and names. Each new island has 335 to 422 trees and a fair start, and a sea path leads to it. The ship needs 5 to 17 seconds to the nearer one and 18 to 32 to the other.

They exist only in new island games. The classic archipelago, single islands, scenarios and chapters keep their terrain to the byte.

### D2: Nobody's islands

An island to settle has no owner. Nobody can build there, no forester plants there, no route stops there. World generation finds its town center site and plants its starter grove as today, but leaves out the building, and `IslandGame` keeps the site. So the terrain doesn't depend on the difficulty, and the landing needs no search.

With today's site rule their town centers would stand 17 to 44 tiles from the port site that faces home. So the two new islands take the site rule of "Home town near the coast", facing home. The others keep today's site, because rivals sit on them at other difficulties.

On a small island that rule can find no open 5×5 square near a coast: seeds 9, 132, 151, 209 and 242 of seeds 0 to 299. Only then, and only on the two new islands, the square may hold forest, and world generation clears it, as the starter grove also changes terrain. The candidates are tried in the same order. On each of these seeds a lumberjack hut within 10 tiles of a port still has at least 14 trees in reach. The margin is smallest on seed 209: 14 on the best site, 12 if the hut stands on open grass, and 8 within 8 tiles of a port. The offer goes to the nearest island first, by sea path from home.

### D3: What #439 and #440 need to change

Proposed here, not edited:

- **#440, D9:** the seat rule becomes `min(rivals, islands − 3)` in island games. One island beside home and hops is always left to settle. The orchestrator accepted this on 2026-12-26, and it is noted on both PRs. With `islands − 2` a five-island map on Hard has none. Its default of five islands then seats two rivals on Hard, so Hard needs six to keep three.
- **#439, D14:** the same rule, since both state it.
- **#439, M2:** "forest richness" exists as a planned label. This change makes one value of it a rule: old forest. When M2 comes, it takes over the field, and the islands of this change count as its richest forest. Nothing else of M2 is needed: no soil, no ore.

### D4: Why wood

Measured on the 0.3 rules with a scripted player, Normal:

- A home island has 848 to 972 trees (30 maps). From minute 18 on, a growing town has no wood in store, although it pays for 24 to 41 lumberjack huts and 15 to 27 foresters in its first hour (6 maps).
- One mine makes tools for about 32 merchants, and a home island has 2 to 15 mine sites (30 maps, median 7). Ore is not scarce, so an ore island would offer nothing the player lacks.

Four maps, where the town paid $8,000 at minute 18 and then got 60 units a minute for free (three huts' worth):

| Renaissance, in minutes     | Map 0 | Map 1 | Map 2 | Map 3 |
| --------------------------- | ----- | ----- | ----- | ----- |
| Nothing paid, nothing given | 33.8  | 28.8  | 26.3  | 31.8  |
| Paid, wood                  | 29.3  | 26.5  | 26.3  | 29.2  |
| Paid, planks                | 28.8  | 26.8  | 26.3  | 28.8  |
| Paid, ore                   | 32.5  | 28.8  | 26.3  | 32.0  |
| Paid, iron (30 a minute)    | 37.5  | 28.9  | 26.7  | 34.5  |

With wood the 40th merchant also came earlier on every map: minutes 29.3, 26.6, 26.4 and 29.3 instead of 33.8, 29.1, 29.7 and 32.2. No town went bankrupt. Twice the wood brought nothing more, so three huts on the island are enough.

The free goods started at once, without a port or a sail. So the table shows what wood is worth, not what the change will do. The last row is a warning: $8,000 for something the town doesn't need makes the Renaissance up to four minutes later. A town that pays and then waits long for its wood could end up there too. The sweep in D9 has to show that it doesn't.

### D5: Old forest

On an island to settle, also after it is settled, a tile that a lumberjack hut cleared becomes forest again after 400 ticks (40 seconds), if it is still open grass. A hut fells one tree every 30 ticks, so 14 trees in reach keep it at full pace, and foresters are not needed. Building on the tile ends it. The number is content.

A denser forest alone doesn't work: the island would hold about 1,500 wood, which a growing town uses in a quarter of an hour.

### D6: The price

- $10,000, $15,000, $20,000 and so on, by the number of islands settled in this game. Chosen from the sweep, see D9.
- The offer needs the price plus $1,000. The till keeps at least $1,000 at the moment of paying.
- The price includes the settlers, a ship of the default class, 40 wood and 20 planks: what the hops island starts with, enough for a port and a few huts.

**Rejected: the town's own ship and cargo.** At minute 18 the four towns held 0 to 1 wood, and the only ship carries the hops. The player would have the money and still could not sail, or would stop the beer to do it. It also needs a loading step, a home port, and rules for lost cargo. All in one price needs none of these. It leaves a second ship behind, which is what brings the wood home.

### D7: Voyage and landing

1. `SettleIsland` checks: the island is to settle, no voyage is under way, the till holds the price plus $1,000, and a sea path leads from home to the island. Then it takes the price and puts the ship on the water: at a home port if there is one, otherwise where the first ship started.
2. The ship sails by itself. It has no route and takes no orders until it lands. The island is reserved: nobody else can claim it.
3. `RecallSettlers` works until the landing. The full price is back at once, and the ship and its load leave the game. No fee, no wait, no question.
4. When the ship reaches the coast, the island becomes the player's. The town center goes up in the building's normal stages, over 100 ticks, with the goods in it. The ship stays at anchor and is the player's.
5. If the ship can't land, for whatever reason, step 3 happens by itself, with a note.

| Case                        | Money                                                                                  | Goods and ship                 |
| --------------------------- | -------------------------------------------------------------------------------------- | ------------------------------ |
| Called back                 | all back                                                                               | gone, they came with the price |
| Can't land                  | all back                                                                               | gone                           |
| No sea path                 | not taken, the offer says so                                                           | —                              |
| A rival is there first      | not taken: only an island that is still free can be paid for, and a voyage reserves it | —                              |
| Saved and loaded on the way | as before                                                                              | the voyage goes on             |

No rival settles in this change. The row about a rival is the rule for release 5. The saving line then moves to the next island.

**Never a trap.** A small town spends $80 to $130 a minute on upkeep and earns more than that. So $1,000 lasts at least seven minutes without any income. In ten games of an hour (Normal and Hard, seeds 0 to 4, events off) a test took everything above $1,000 away from a small town, again and again, from minute 12 on. After first reaching $1,000 no till fell below $905. In six growing towns the same test led to no bankruptcy. While the ship sails, calling back is a way out that always works. After the landing nothing on the new island costs upkeep until the player builds there.

### D8: The goal card

The place holds one card, in the order of #759: "Set sail", First steps, next goal. The saving line is the foot of the next goal card, not a card of its own.

| State                 | Line                                         | Tap                      |
| --------------------- | -------------------------------------------- | ------------------------ |
| Not enough money      | Save for Stillwick, $5,640 of $11,000, a bar | the island and its offer |
| Can pay               | Settle Stillwick now (green)                 | the island and its offer |
| Under way             | Settlers on their way                        | the ship                 |
| Landed, no port there | Stillwick: build a port                      | the tray at the port     |
| Port, no wood route   | Bring the wood home                          | the port's card          |
| Done                  | Save for the next island                     | —                        |

- The folded capsule turns green when the town can pay.
- In the last age there is no goal, so the line stands alone in the same place. Without an island to settle there is no line.
- A player who hid the card finds the offer in "Ships & islands".
- "Set sail" is still first. A player in the middle of it doesn't see the line.

**iPhone on its side.** An iPhone SE has 375 points of height there, and 307 below the top row. The open goal card is taller than that. So its title and its foot are fixed, the line under the title is left out, and the goal's rows scroll between them. The offer card fits whole, at 291 points in German. While it is open, the goal card and its capsule make way. When larger text doesn't fit, the text above the button scrolls and the button stays fixed.

**Options on the canvas** (A and 2 approved by the orchestrator on 2026-12-26)**:** A, the line (recommended). B, a goal of its own before "Merchants": clear, but "Save $11,000" is mostly waiting and hides what the player can do meanwhile. C, only the list and one note: quiet, but the player learns what to save for only when they already have the money.

**The arrival:** 1, a note that says it is done. 2, a note with "Watch", then the town center goes up (recommended). 3, a full page: it takes the player out of the town for something they can see on the map.

### D9: The sweep

`IslandSettlementSweepTests`, in CityCore, like `IslandGameSweepTests`. The scripted player really settles: it waits for price plus reserve, sends, waits for the landing, builds a port and three huts beside the forest, and sets the home route for wood. For a second island it does the same again. It never gets goods or money from the test.

- **Games:** small town (3 houses of citizens) and growing town, Easy, Normal and Hard, seeds 0 to 9, 60 minutes, events off, and seeds 0 to 4 once with events on. Each has a twin that never settles.
- **Prices:** first island $6,000, $8,000 and $10,000, the second at 1.5 times. Reserve $500 and $1,000. Choose the highest price that meets all goals and gates.

|        | Must hold                                                                                                                                              |
| ------ | ------------------------------------------------------------------------------------------------------------------------------------------------------ |
| Goal 1 | On Normal, at least one purchase over $1,000 within the first hour, on every map, for both towns                                                       |
| Goal 2 | Small town at minute 60: under $15,000 with one island                                                                                                 |
| Goal 3 | Small town at minute 60: under $5,000 with two                                                                                                         |
| Goal 4 | 4 of 5 testers can say after an hour what they want next (playtest, not the sweep)                                                                     |
| Gate 1 | No bankruptcies, and the till never below zero in the ten minutes after paying                                                                         |
| Gate 2 | Growing town, map by map against its twin: the middle difference is 0 or earlier, no map more than 1 minute later                                      |

**Where they hold.** Both gates hold on Easy, Normal and Hard, each difficulty with its own maps and its own middle difference. A town that doesn't get there within the hour, while its twin does, counts as later than any limit. The other way round counts as earlier than any, and two towns that both don't get there count as level.

**Why the difference on each map (2026-12-29).** Gate 2 first compared the median time of the settlers with the median time of the twins. The two medians can come from different maps, so it failed on 12% of five-map picks even on the game as it then was. Goals 1 to 3 are pass or fail on Normal only. On Easy and Hard the sweep reports the same numbers and never fails on them:

| Reported per difficulty and town                                                         | Normal        | Easy, Hard |
| ---------------------------------------------------------------------------------------- | ------------- | ---------- |
| Maps with a first and with a second purchase in the hour, of 10                          | goal 1        | reported   |
| Minute of the first and second purchase: earliest, median, latest                        | reported      | reported   |
| Small town's money at minute 60 after one and after two islands: lowest, median, highest | goals 2 and 3 | reported   |
| The same for the twin that never settles                                                 | reported      | reported   |

If Hard buys nothing within the hour, or Easy buys everything, that is a finding for the price decision, not a failed test.

**Why not "no later on any map".** Two games that differ in one purchase drift apart by chance, so a few ticks later on one map says nothing. The table still lists every map that is later than its twin, with both minutes.

It also prints: minute of each purchase, minute of the first wood home, wood brought home in an hour, money from selling wood, and the lowest till. If selling the new wood earns the price back within 20 minutes, the island is a money machine, and we look at D5 before going on.

Its small town uses one hut and buys a second island only if it can pay. If a goal fails, the prices change first, then the regrowth. The four goals and two gates don't change without a decision.

**Result (2026-12-29).** $10,000 for the first island, $15,000 for the second and a $1,000 reserve. At this price no small town on Normal buys a second island within the hour, so goal 3 has nothing to measure. The orchestrator accepted that knowingly: the second island is something to grow towards. Goal 4 waits for the playtest.

The six settings, with events off and medians on Normal:

| First island, reserve | Maps   | Goal 2        | Goal 3             | Gates                                             | Small town buys, minute |
| --------------------- | ------ | ------------- | ------------------ | ------------------------------------------------- | ----------------------- |
| $6,000, $500          | 0 to 4 | miss, $16,600 | miss, $7,000       | miss: Hard map 0                                  | 22.7 and 44.2           |
| $6,000, $1,000        | 0 to 4 | miss, $16,600 | miss, $7,000       | pass                                              | 23.8 and 45.2           |
| $8,000, $500          | 0 to 9 | pass, $14,500 | pass, $2,000       | miss: Hard map 5, 40th merchant 47.4 against 45.2 | 27.5 and 55.4           |
| $8,000, $1,000        | 0 to 9 | pass, $14,500 | pass, $2,100       | miss: Easy, 40th merchant, map 4 and median       | 28.8 and 56.5           |
| $10,000, $500         | 0 to 4 | pass, $12,700 | nothing to measure | pass                                              | 31.8, no second         |
| $10,000, $1,000       | 0 to 9 | pass, $12,600 | nothing to measure | pass                                              | 33.2, no second         |

With events on (maps 0 to 4), $8,000 and $10,000 with a $1,000 reserve meet everything that can be measured.

The gates run weekly on seeds 0 to 4, Normal and Hard (`rival-sweep`). A game takes about eight minutes in a debug build, too long for every pull request.

### D10: Old saves and running games

- `IslandGame` gets four fields: the islands to settle with their site, state and landing water (default: none), the voyage (default: none), the tiles growing back (default: none), and where the first ship started, which is where settlers set out from without a home port (default: none). The landing water and the order of the offers are fixed when the game is made.
- A save from before has none of them. Every island that was the player's stays the player's, with or without buildings, for free. It sees no line and no offer, and its forest doesn't grow back.
- A game in progress when the update arrives is such a save. Nothing changes in it.
- **Rejected:** offering the untouched free islands of old saves for money. It would take away something the player has, and on Hard there is none to offer.
- To get the offer, start a new game. The release notes say so.

### D11: Texts

"Town center" is "Rathaus" in German, as everywhere in the game. Names of islands and all numbers are placeholders.

| Where               | English                                                                                 | German                                                                                       |
| ------------------- | --------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------- |
| Line, saving        | Save for %@                                                                             | Spare für %@                                                                                 |
|                     | %1$@ of %2$@ · wood grows back                                                          | %1$@ von %2$@ · Holz wächst nach                                                             |
| Line, can pay       | Settle %@ now                                                                           | %@ jetzt besiedeln                                                                           |
|                     | Old forest: wood that grows back                                                        | Alter Wald: Holz wächst nach                                                                 |
| Line, under way     | Settlers on their way                                                                   | Siedler sind unterwegs                                                                       |
|                     | They land on %1$@ in about %2$lld seconds                                               | Landung auf %1$@ in etwa %2$lld Sekunden                                                     |
| Line, no port       | %@: build a port                                                                        | %@: Baue einen Hafen                                                                         |
|                     | Then ships can bring the wood home                                                      | Dann holen Schiffe das Holz heim                                                             |
| Line, no route      | Bring the wood home                                                                     | Hol das Holz heim                                                                            |
|                     | Tap the port on %@                                                                      | Tippe auf den Hafen von %@                                                                   |
| Offer               | Nobody lives here yet                                                                   | Hier wohnt noch niemand                                                                      |
|                     | Old forest                                                                              | Alter Wald                                                                                   |
|                     | Felled trees grow back by themselves. Lumberjacks here need no foresters.               | Gefällte Bäume wachsen von selbst nach. Holzfäller brauchen hier keine Förster.              |
|                     | Settlers, a ship, %1$lld wood and %2$lld planks                                         | Siedler, ein Schiff, %1$lld Holz und %2$lld Bretter                                          |
|                     | Stays in your till                                                                      | Bleibt in deiner Kasse                                                                       |
|                     | Send settlers · %@                                                                      | Siedler schicken · %@                                                                        |
|                     | Until they land you can call them back. You get everything back.                        | Bis zur Landung kannst du sie zurückrufen. Dann bekommst du alles zurück.                    |
| Offer, too early    | %@ more and they can sail                                                               | Noch %@, dann segeln sie los                                                                 |
|                     | The island costs %1$@. %2$@ always stays in your till.                                  | Die Insel kostet %1$@. %2$@ bleiben immer in deiner Kasse.                                   |
| Offer, not its turn | %@ comes first                                                                          | Zuerst kommt %@                                                                              |
| Voyage              | Settlers sail to %@                                                                     | Siedler segeln nach %@                                                                       |
|                     | They land in about %1$lld seconds. If you call them back, your %2$@ comes back too.     | Sie landen in etwa %1$lld Sekunden. Rufst du sie zurück, bekommst du auch deine %2$@ zurück. |
|                     | Follow ship / Call back                                                                 | Schiff folgen / Zurückrufen                                                                  |
| Called back         | Your settlers are back                                                                  | Deine Siedler sind zurück                                                                    |
|                     | %1$@ is in your till again. %2$@ can wait.                                              | %1$@ sind wieder in deiner Kasse. %2$@ kann warten.                                          |
| Landing             | Your settlers have landed                                                               | Deine Siedler sind gelandet                                                                  |
|                     | They are building a town center on %@.                                                  | Sie bauen auf %@ ein Rathaus.                                                                |
|                     | Watch / Not now                                                                         | Ansehen / Nicht jetzt                                                                        |
| Yours               | %@ is yours                                                                             | %@ gehört dir                                                                                |
|                     | %1$lld wood and %2$lld planks are in the new town center. The ship stays with you, too. | Im neuen Rathaus liegen %1$lld Holz und %2$lld Bretter. Auch das Schiff bleibt bei dir.      |
|                     | Build a port / Later                                                                    | Hafen bauen / Später                                                                         |
| List                | Nobody lives here · old forest                                                          | Unbewohnt · alter Wald                                                                       |
|                     | You can settle %@                                                                       | Du kannst %@ besiedeln                                                                       |
| Rejected            | Nobody lives on %@ yet. Send settlers first.                                            | Auf %@ wohnt noch niemand. Schick zuerst Siedler.                                            |
|                     | No ship can reach %@.                                                                   | Kein Schiff kommt nach %@.                                                                   |

## Determinism

The voyage and the regrowth are part of the world, run in the tick in a fixed order, and use no random numbers. Sending and calling back are commands.

## Risks / Trade-offs

- [A growing town pays at minute 18 and its merchants come later, because the first wood takes time] → gate 2 checks it, and the table names each map that is later. If it fails, a lower price or more wood in the ship comes first, not a later offer.
- [The player pays and doesn't know what to do on the island] → one next step at a time on the line, and a playtest question.
- [Wood without limit makes foresters useless] → only on these islands, and it must be shipped. The sweep prints both.
- [The card gets 70 points taller on a 375-point iPhone] → it still ends above the bar, and it folds.
- [A ship that leaves the game when called back looks odd] → the camera is usually at home, and a note says the settlers are back. Sailing home would add a state and delay the money.
- [Seven islands cost more to simulate] → measure the tick time in the first PR.
- [The new islands go when generated maps come] → saves keep their terrain, so nobody loses one.
