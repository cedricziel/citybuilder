## Why

A new lumberjack fells every tree in reach in about half a minute, then stands under a red badge. Three playtesters ran into it, and none expected it (#797). A forester doesn't settle the matter: with one beside the lumberjack, the badge still shows a third of the time and blinks about 13 times a minute, and the wood is down to one tree or none.

Direction A of #797 (say how long the trees last, and whether a forester plants there) is decided, but not built. This change is direction B: the wood itself lasts.

## What Changes

- **BREAKING (balance):** a tree gives **2 wood** instead of 1, and a lumberjack takes **6 seconds** for it instead of 3. One lumberjack still makes 20 wood a minute.
- **BREAKING (balance):** a forester plants a tree every **5 seconds** instead of 4. Winter still halves that.
- A forester plants **within a lumberjack's reach first**, and only then on the rest of its ground.

What the player gets:

| | Today | Then |
|---|---|---|
| 11 trees, no forester | bare after 33 s, 11 wood | bare after 66 s, 22 wood |
| One forester beside one lumberjack | badge a third of the time, 0 or 1 tree | no badge, winter included; a forester that comes in winter to fewer than 5 trees first leaves it bare for a while |
| Wood from that pair | 13.5 a minute, 8 in winter | 20 a minute all year |
| A town's first ten minutes | 62 wood a minute | 75 |

A town makes a fifth more wood in its first ten minutes and an eighth more in the next ten. `design.md` D1 and D5 say why that is accepted.

A lumberjack without a forester still runs out. That is the rule of the game, and direction A is what says it.

Not in this change: the words of direction A, trees that regrow by themselves at home, a size or age for trees, costs, the work radius of 2.

## Capabilities

### New Capabilities
- (none)

### Modified Capabilities
- `goods-and-production`: what a lumberjack's cycle gives and how long it takes.
- `forestry`: the forester's pace, and where it plants first. The old forest scenario counts fewer, richer cycles.
- `economy`: a new gate, no town without the market goes bankrupt on Normal.
- `island-settlement` (of the open change `settle-a-new-island`): gate 2 compares each map with its own twin.

## Impact

- **CityCore:** three numbers in `GameData/packs/core.yaml`, about 20 lines in `ForestrySystem.swift`, and tests that count in 30 or 40 ticks.
- **CityUI:** no new text. The recipe line on the card reads "2 wood" from the data. The words of direction A must come from the game data too, not from fixed numbers.
- **design/web:** none.
- **Saves:** no version bump and no new field. See `design.md` D6.
- **Rivals:** the same rules, no change to their AI.
- **Balance:** all games. The sweeps in `design.md` must pass before it merges.
- **Dependencies, build tools:** none.
- **Sweeps:** one new test in the solvency sweep, and a new rule for gate 2 of the settlement sweep (`design.md` D9 and D10).
- **Size:** three PRs, each well under 500 lines (`design.md`, "PRs").
