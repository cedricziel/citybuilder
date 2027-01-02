## Context

A lumberjack's cycle is a recipe in `GameData/packs/core.yaml`: 1 wood, 30 ticks. When it ends, `clearHarvestedForest` turns the first tree in reach (2 tiles around the plot, row by row) into grass. A forester has `plantTicks: 40`. Every 40 ticks, or 80 in winter, it turns the first open grass tile in its own reach into forest. `BuildingIssue.noTreesInReach` is the red badge: no tree in reach at this moment.

**Direction A has not shipped.** On `main` at 19eeb45ca the placement label still says "%lld trees in reach" and nothing else, both cards show only the count, and the badge's sentence is "No forest within %lld tiles: build a forester beside it", whether a forester stands there or not. The words of A should be built with or right after this change, and take every time from the game data.

### Why it feels broken today

1. **A tree is worth too little.** 1 wood for 3 seconds. A place with 11 trees is worth 11 wood, $80 for the lumberjack.
2. **One forester can't keep up.** 15 trees a minute against 20, and 7.5 in winter.
3. **At a wood without trees, a tree is felled as soon as it stands.** So the count is 0 or 1, and the badge blinks: about 13 times a minute.
4. **A forester plants where no lumberjack reaches.** It fills its own ground row by row. In the test layout 10 of its 22 free tiles lie out of the lumberjack's reach, so almost half of its first trees don't help. That is what "foresters beside them still no help" describes.

## Goals / Non-Goals

**Goals:** one forester beside one lumberjack is a steady supply, all year, without the badge (how late it may come: D2). The wood there still looks like a wood. The first hour's wood income stays within about 10% of today (given up, see D5). Rivals stay viable. Old saves go on without a visible shock.

**Non-Goals:** a lumberjack that lives without a forester at home (islands to settle offer that, for $10,000), direction A's words, new terrain types, a new control for the player.

## How it was measured

A scratch copy of `CityCore` with the numbers as switches, built in release mode, plus the `PlayerBot` of the sweeps. Nothing of it is in this branch.

- **One lumberjack:** a grass map, the lumberjack on a road, its store emptied every tick, foresters touching it left and right from the first tick on. Calendar on. Without a forester 5 minutes from spring, with one or two 16 minutes (4 years).
- **Towns:** the guided bot with the careful mid-game kit and market trade, archipelago, Normal, two rivals. Six maps for 20 minutes, two or three of them for 60 minutes. 60 minutes are 15 years, because a year is 4 minutes.
- **Rivals:** as in `RivalViabilityTests`, 15 years, maps 0 and 1.

The bot is not a player. It places a forester wherever it shares 4 open tiles with a lumberjack, then builds over that ground, and never tears anything down. After 40 minutes only 3 to 5% of its lumberjacks still share 6 or more tiles with a forester, and about two thirds of its foresters have no room to plant. So the badge is counted twice: over all lumberjacks, and over the **served** ones, which share at least 6 free tiles with a forester. The second one is what these numbers can change.

Limits: few maps, no crown orders, no seasonal events, no island games, no playtest. The sweeps in CI decide.

## What happens today

### One lumberjack

| Start | Foresters | Wood a minute | In winter | Bare for the first time | Badge shows | Trees in reach, later |
|---|---|---|---|---|---|---|
| 4 trees | 0 | 4 in all | 0 | 12 s | from then on | 0 |
| 9 trees | 0 | 9 in all | 0 | 27 s | from then on | 0 |
| 11 trees | 0 | 11 in all | 0 | 33 s | from then on | 0 |
| 4 trees | 1 | 13.3 | 8 | 39 s | 33% of the time, 201 times | 0 or 1 |
| 9 trees | 1 | 13.5 | 8 | 75 s | 33%, 192 times | 0 or 1 |
| 11 trees | 1 | 13.6 | 8 | 99 s | 32%, 186 times | 0 or 1 |
| 4, 9 or 11 trees | 2 | 20 | 20 | never | never | 11 on average, 6 at least |
| 9 trees, one forester 60 s after the lumberjack | 1 | 12.7 | 8 | 27 s | 37%, 195 times | 0 or 1 |

Winter changes nothing for a lumberjack alone: it fells at the same pace, and 9 trees last 27 seconds. So today's real rule is two foresters for each lumberjack, and nothing says so.

### What a town makes and wants

Wood a minute, Normal. "Wants" is the same bot with 40 wood put into its town center whenever it falls below that, so wood never holds it back.

| Minutes | Made today | Used today | Wants | Houses today | Sawmills without wood today |
|---|---|---|---|---|---|
| 0 to 10 | 62 | 51 | 74 | 21 | 6% of the time |
| 10 to 20 | 196 | 187 | 268 | 43 | 5% |
| 20 to 40 | 196 | 196 | 353 | 59 | 41% |
| 40 to 60 | 166 | 166 | 340 | 59 | 54% |

The first two rows are six maps, the last two are three. "Wants" is two maps, and that town has 72 houses at the end, so at 60 houses the need is about 280 wood a minute (in proportion). A town with 59 houses makes 166. Nearly all of it goes to the sawmills, for the houses' planks and the workshops.

So the first 20 minutes are supplied well enough, and after that wood is short.

## Options

Each option as *wood per tree / ticks per tree / ticks per planted tree*. Today is 1 / 30 / 40.

| | What changes |
|---|---|
| **1. A richer, slower tree** | 2 / 80 / 60, and foresters plant in a lumberjack's reach first |
| **1b. The same, at today's pace of wood (chosen)** | 2 / 60 / 50, and foresters plant in reach first |
| **2. A forester that keeps pace** | 1 / 30 / 30, and no slowdown in winter |
| **3. Leave some trees standing** | 1 / 30 / 40, and a lumberjack stops at 4 trees |

### One lumberjack

| | Today | 1 | 1b | 2 | 3 |
|---|---|---|---|---|---|
| 4 / 9 / 11 trees alone last | 12 / 27 / 33 s | 32 / 72 / 88 s | 24 / 54 / 66 s | 12 / 27 / 33 s | 0 / 15 / 21 s |
| and give | 4 / 9 / 11 wood | 8 / 18 / 22 | 8 / 18 / 22 | 4 / 9 / 11 | 0 / 5 / 7 |
| One forester: wood a minute, winter | 13.5, 8 | 15, 16 | 20, 20 | 20, 20 | 13.2, 8 |
| One forester: badge | 33% | never | never | never | never, but it stands idle 34% |
| One forester: trees, average and lowest | 0.7, 0 | 12.7, 10 | 10.6, 8 | 7, 7 | 4.7, 4 |
| One forester, 60 s late: badge | 37% | never | 1% | 4% | never, idle 38% |
| One forester, 60 s late: trees later | 0.7 | 11 | 7.2 | 1 | 4.7 |
| Two foresters: wood a minute | 20 | 15 | 20 | 20 | 20 |

The rows with foresters start with 9 trees. Winter shows 16 instead of 15 because a minute holds 7 or 8 cycles.

### Towns

Wood a minute, Normal, archipelago.

| | Today | 1 | 1b | 2 | 3 |
|---|---|---|---|---|---|
| First sawmill / first house stands at tick | 81 / 171 | 81 / 171 | 81 / 171 | 81 / 171 | 81 / 171 |
| Minutes 0 to 10 | 62 | 60 (−4%) | 75 (+20%) | 73 (+18%) | 29 (−53%) |
| Minutes 10 to 20 | 196 | 207 (+5%) | 221 (+13%) | 232 (+18%) | 88 (−55%) |
| Badge on served lumberjacks, minutes 0 to 10 and 10 to 20 | 29%, 28% | 3%, 7% | 4%, 12% | 6%, 7% | 0%, 0% (idle instead) |
| Badge on all lumberjacks | 40%, 53% | 17%, 34% | 18%, 42% | 18%, 34% | 6%, 17% (idle instead) |
| Residents at minute 20 | 87 | 92 | 101 | 101 | 73 |
| Money at minute 20 | $15,600 | $15,900 | $20,100 | $19,000 | $10,200 |

The first sawmill and house don't move because they are paid from the starter stock.

The whole hour, which is 15 years:

| Map | Today | 1 | 2 |
|---|---|---|---|
| 0 | 13,700 wood | 14,100 (+3%) | 15,300 (+12%) |
| 1 | 7,000 | 9,400 (+34%) | 10,800 (+55%) |
| 2 | 8,700 | 12,900 (+48%) | not run |

| Minutes 20 to 60, option 1 against today, three maps | Today | 1 |
|---|---|---|
| Wood a minute, minutes 20 to 40 / 40 to 60 | 196 / 166 | 242 / 230 |
| Sawmills without wood | 41% / 54% | 20% / 22% |
| Lumberjacks built | 34 | 40 |
| Money at minute 60 | $178,000 | $196,000 (+10%) |

Option 1b has no full hour. A close relative, 2 / 60 / 40, made 13% and 78% more wood than today on maps 0 and 1. Option 3 ran one hour on the single island: 3,500 wood against 6,900.

### Rivals

Mean residents after years 3, 5 and 15, maps 0 and 1. In brackets the lowest rival in year 5, and the floor of the sweep.

| | Today | 1 | 2 | 3 |
|---|---|---|---|---|
| Easy | 24, 20, 18 (18, floor 8) | 33, 26, 22 (26) | not run | not run |
| Normal | 56, 52, 52 (36, floor 20) | 52, 52, 51 (37) | 61, 54, 54 (44) | 9, 9, 9 (4): **fails** |
| Hard | 96, 96, 96 (78, floor 30) | 105, 104, 105 (95) | not run | not run |

With option 3 a rival cuts almost no wood after its opening. The likely reason: its rules count the trees that are left standing as wood to come. I did not trace it.

## Decisions

### D1: 2 wood for a tree, 6 seconds each

This doubles what a place is worth and halves the pace of the axe. "11 trees in reach" then means 66 seconds and 22 wood, not 33 seconds and 11. A lumberjack still makes 20 wood a minute.

- *2 wood in 8 seconds (option 1).* Chosen first, and dropped after the sweeps (2026-12-29). The wood for a town's first farm came too late: 6 of 30 towns that use neither the market nor the guide went bankrupt on Normal. At 6 seconds none does (D9).
- *3 wood in 9 seconds.* 11 trees last 99 s and give 33 wood. With today's forester one would nearly keep two lumberjacks going (by the numbers, not measured), so foresters stop mattering.
- *1 wood, only slower.* A place would be worth as little as today, and the first hour would starve.

### D2: A forester plants every 5 seconds, half as fast in winter

A lumberjack needs 10 trees a minute. A forester plants 12, and 6 in winter: 10.5 over the year. So the wood grows for three seasons and gives back some trees in winter. Winter stays visible on the forester and costs a pair that already stands nothing.

The reserve is small, so a forester that comes late in a wood's life is not the same as one that was there from the start. Measured with 9 trees and one forester:

| The forester comes in | Never bare when this many trees are left |
|---|---|
| Spring, summer, or with the calendar off | 1 or more |
| Autumn | 3 or more (with 3, 6 trees only after 4 minutes) |
| Winter | 5 or more |

With fewer, the wood can be bare for a while in winter and then recovers. That is fine: no badge shows while a forester can grow the next tree.

- *Leave it at 4 seconds.* Measured as 2 / 60 / 40: 13% and 78% more wood in the hour than today on maps 0 and 1. More than a steady pair needs.
- *6 seconds.* 8.75 trees a minute over the year, less than a lumberjack needs.

### D3: Foresters plant in a lumberjack's reach first

The first open grass tile, row by row, that lies in the reach of a lumberjack of the same owner, standing or being built. With none, the first open tile of its ground, as today.

With a forester that comes 60 seconds late, the wood later holds 11 trees on average instead of 8.5, and 8 at least instead of 5. In towns it takes the served badge from 5% to 3% in the first ten minutes (both measured with option 1's values). It costs nothing, and it does what players believe already happens.

- *Leave it out.* The numbers of D1 and D2 carry most of the effect. This one is worth having because a player judges a forester in its first minute.

### D4: Not chosen

- **Option 2, a forester that keeps pace.** It cures the badge, but the new lumberjack still clears 11 trees in 33 seconds. That is the surprise in #797. Planting at exactly the felling pace also only keeps what is there: a wood that is bare once stays at 1 tree. And it brings 18% more wood in the first 20 minutes.
- **Option 3, leaving trees standing.** It looks best, and halves the first hour's wood. Rivals fail their floor. The player also sees trees and an idle lumberjack, which needs an explanation of its own. With new trees that must grow for 30 seconds first it gets slower still (12.9 wood a minute with one forester), and needs new state in the save and new art.
- **Trees that grow back at home.** That is what a new island sells for $10,000.

### D5: The first hour's income

| | Against today |
|---|---|
| Wood, minutes 0 to 10 | +20% |
| Wood, minutes 10 to 20 | +13% |
| Money at minute 20 | +29% ($20,100 against $15,600) |
| Residents at minute 20 | 101 against 87 |

This is more than the 10% the goals ask for. It is accepted, because the values that stay within it bankrupt towns without a market (D1). The whole hour was not measured with these values. The settlement sweep's goals on the small town's money must still hold.

### D6: Old saves

Nothing to migrate. The numbers are not in the save, and a cycle that runs goes on from where it is. No tree appears or disappears on loading.

| Town in the save | What the player sees |
|---|---|
| Lumberjack with one forester | The badge stops and the count climbs, though a wood of fewer than 5 trees can go bare in its first winter. Wood 20 a minute instead of 13.5 |
| Lumberjack with two foresters | Wood stays at 20 a minute and the wood gets thicker. One forester is free for a second lumberjack |
| Lumberjack at a large wood, no forester | 20 a minute as before, but 32 trees last 192 s instead of 96 s and give 64 wood instead of 32 |
| Bare lumberjack | As before |

Nobody loses. The release notes should say "one forester is now enough for one lumberjack".

### D7: Rivals and other rules

- Rivals and bots build by thresholds in trees (4 left, 6 for a new place). They stay. A rival counts a tree as 1 wood to come, which is now careful. Counting 2 gave the same towns in both Normal games, so it stays too.
- Charcoal (2 wood) and planks (1 wood) don't change. Neither does what anything costs.
- The crown's wood orders are sized by the town's output, so they grow with it a little.
- **Islands to settle:** trees there come back after 40 seconds. A lumberjack still makes about 20 wood a minute there, and needs about 7 trees for it instead of 14 (by the numbers, not measured). The regrow time stays.

### D8: Framework and determinism

Only `CityCore` and its game data change, with Foundation alone. The planting rule reads buildings and terrain, takes foresters in entity order and tiles row by row, and never touches the random numbers. "In reach of any lumberjack" doesn't depend on the order in which lumberjacks are looked at. So a replay stays byte-identical. The digests of played worlds change and are recorded again in the PR that causes it.

### D9: Towns without a market have their own gate

The solvency sweep only compared towns with the market against towns without it. It passed while 6 of 30 went bankrupt on both sides of the comparison. It now also asks that none of the 30 without the market goes bankrupt on Normal. The same test fails with 80 ticks a tree (6 of 30).

### D10: The settlement sweep compares each map with its twin

Gate 2 of `settle-a-new-island` compared the median time of the settlers with the median time of the twins. The two medians can come from different maps, so it failed on 12% of five-map picks even on the game as it was. It now takes each map's difference to its own twin: the middle one is 0 or earlier, and none is more than 600 ticks later. A settler that never gets there while its twin does is later than any limit. The ship gate stays at 1.25.

### D11: The islands sweep's script buys the whole import

The first islands run with the new pace failed on one expectation: on map 0, the town that buys its beer by hand never reached 40 merchants. The cause is the script, not the game. It took at most 8 beer at once, from the time when the Renaissance import was 7. `steady-the-merchants` raised the import to 10. The town center uses up the 8, and the last 2 come later and go the same way. Buying all 10 at once brings all 30 maps to 40 merchants, including the 22 minutes that map 1 had to wait before. The gate, its maps and the game values stay. The settlement sweep uses the same script.

## Risks / Trade-offs

- [The first 20 minutes get richer, and money comes faster in a game that has much of it after the first hour] → Accepted for D1. The settlement sweep's goals on the small town's money must still hold.
- [A new island is less worth its price, because home has more wood] → The settlement sweep's two gates. If they fail, shorten the regrow time before touching the price.
- [The bot's towns still show the badge on many of their lumberjacks late in the hour] → That is ground, not pace: they build over it. Direction A must tell "no forester plants here" from "waits for the next tree".
- [1b has no full hour and no rival measurement, and the maps were few] → Nothing merges on these numbers alone; the CI sweeps have ten maps.
- [Fewer felled trees make the woodcutter on the map look slow] → Its walk is drawn on its own clock (40 ticks of work) and fits 60 ticks better than 30. Look at it once in the game.

## Tests and sweeps

**Failing tests first (CityCore):**

1. A lumberjack adds 2 wood and clears one tree every 60 ticks.
2. A lumberjack with 11 trees and no forester has a tree in reach for at least 65 seconds.
3. One forester touching one lumberjack, 9 trees, four years with the calendar on: never `noTreesInReach`, at least 18 wood a minute in every season, never fewer than 6 trees after the first year.
4. The forester comes late. With 2 of 9 trees left and the calendar off, and with 5 left on the first day of winter: never `noTreesInReach`. With 2 left in winter the wood goes bare and then recovers.
5. A forester plants after 50 ticks, and after 100 in winter.
6. A forester plants a tile in a lumberjack's reach before an earlier one outside it; without a lumberjack, row by row; a rival's lumberjack doesn't count.
7. A lumberjack with 15 of 16 wood in its store waits and says that its store is full.
8. A save from before with a lumberjack in mid-cycle loads, keeps its trees, and finishes the cycle.

**Existing tests that must change:** "Forester and lumberjack hut sustain each other" (50 cycles in 2,400 ticks become 39), "A hut lives without a forester" (190 cycles in 6,000 ticks become 99), planting at 40 and 80 ticks become 50 and 100, and the tests in `ChainTests`, `SupplyAndCatchmentTests`, `M4Tests` and `RivalForestryTests` that count in 30 or 40 ticks. The digests in `ClassicWorldTests`.

**Must stay green as they are:** `FirstSawmillTests`, `FirstStepsTownTests`, `RivalViabilityTests` (3 years), `OldForestTests` apart from the count, the save fixtures in `CityPersistence`, the determinism gate on macOS and Linux.

**Sweeps on the branch of PR 3, before it merges** (`rival-sweep.yml`, all jobs, next to a run of `main`):

| Sweep | Must hold |
|---|---|
| rivals | the floors after year 5; no rival empty after year 2 or in debt for a year |
| solvency | no bankruptcies on Normal, with or without the market; guided Hard starts have 25 residents or more; the order kit fills half |
| islands | the four gates; merchants in years 6 to 8 no lower than on `main` |
| settlement | both gates (gate 2 as in D10), and the money goals of the small town |
| pacing, easy, normal, hard | no gate; report years to the first merchant and to the Renaissance. More than 10% later in the median is a reason to stop |

Any miss goes to the orchestrator with the numbers.

## PRs

| PR | Content | Size, with tests |
|---|---|---|
| 1 | Tests only: those that count a lumberjack's or forester's ticks read them from the game data. No behaviour changes | about 120 lines |
| 2 | Tests 4 and 6, then D3 in `ForestrySystem.swift`. Spec delta for `forestry`. New digests | about 150 lines |
| 3 | Tests 1 to 3, 5, 7 and 8, then the three numbers in `core.yaml` and `make gamedata`. Spec deltas for both capabilities. New digests. The sweeps' table in the PR | about 250 lines |

Test 4 has today's numbers in PR 2 (three plantings in reach after the first three cycles) and gets its final form in PR 3. No canvas: nothing is drawn differently. Direction A is its own change, best right after PR 3.

## Open Questions

None. All three are answered (2026-12-29):

1. **1 or 1b?** 1b: 2 wood a tree, 60 ticks a tree, a tree planted every 50 ticks (half as fast in winter), and planting in a lumberjack's reach first. Option 1 was chosen first. The sweeps then showed that with 80 ticks 6 of 30 towns that use neither the market nor the guide go bankrupt, because the wood for the first farm comes too late. With 60 none does.
2. **Is more wood in the first hour accepted?** Yes (D5).
3. **Does direction A ship in the same release?** Yes.

If a sweep misses its bar, the numbers go to the orchestrator. Nobody tunes a value on their own.
