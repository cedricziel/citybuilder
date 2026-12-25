## Why

A newcomer's first hour on a phone (0.2.21) lost about 16 minutes to roads. Two of the causes are bugs.

- **A joined road is reported as not joined.** Most of the simulation asks `anyAdjacentRoad` for a building's road and gets the first road tile beside it in scan order. If that tile belongs to a dead stub, the building counts as cut off, even when a second road beside it leads to the town center. In the run, a sawmill touched a five-tile stub on its north side. The player closed the gap on its south side, the card kept its red notice, and they demolished the sawmill. A test world with the same layout confirms it: with the stub, the sawmill keeps its 10 planks; without the stub, all 10 reach the warehouse.
- **A drag leaves a hole without a word.** A road drag enqueues every tile it crosses. The simulation drops the ones it refuses, and the session says nothing. Where the drag crosses a corner, it always steps along x first, so it can choose the occupied tile although the other corner tile is free. In the run's save, two pieces of road touch only at a corner beside a farm, and the saved tiles match that rule.

## What Changes

- A building that touches several roads uses a road that serves it: for a store to reach, one that reaches a store. The first tile in scan order still wins among equals, so a town in which every building touches one road network plays exactly as before.
- "Buildings report what stops them" checks every road beside a producer. Houses already do.
- A road drag lays connected tiles only. At a corner it takes the other tile when the first is refused. If neither can be built, the stroke stops, says why once, and goes on when the finger is beside the road again.

Not in this change: which gap is missing and how the game shows it (`show-the-road-gap`), straight-line drags (#411), and roads that are hard to see on snow and autumn grass (#334).

## Capabilities

### New Capabilities
- (none)

### Modified Capabilities
- `road-network`: a building uses any road beside it.
- `warehouses-and-logistics`: every road beside a producer counts for "Buildings report what stops them".
- `platform-shells`: a road drag stays joined.

## Impact

- **CityCore:** `World+Carriers.swift`, `World+BuildingIssues.swift`, `World+Supply.swift` and the other callers of `anyAdjacentRoad` listed in `design.md`. No new saved state. **The simulation changes** for towns in which a building touches two separate road networks; see the checks in `tasks.md`.
- **CityUI:** `GameSession+MapInput.swift` and a small stroke type beside it. iPhone, iPad and Mac share it.
- **Dependencies, build tools:** none.
- **Sizes:** core PR about 150 lines, UI PR about 130 lines, plus tests. Neither needs a canvas: both restore the intended behaviour. The [canvas](https://claude.ai/artifact/Qq9F8deEzXtXGaUnfTjLbu) shows the drag before and after.
