## Why

When a building's road doesn't reach a store, its card says so and stops there. In a newcomer's first hour on a phone, the missing two tiles lay behind a watchtower and under the card itself, at night, in snow. The player looked for them for minutes, more than once. The game knows both ends of the gap. It can show them, and it can build the tiles.

## What Changes

- The red road notice on a card gets a button, **"Show me"**. It closes the card and moves the camera to the gap.
- There the road that reaches the store is lit, the building's own road is marked, and each missing tile stands as a ghost above trees, buildings, night and snow.
- The placement bar names the gap: "2 tiles missing $10, to the town center". The check mark builds all of them as one step with one undo. The cross leaves everything as it was.
- When a tile can't be built, the bar says what blocks it (occupied, water, too little money), the blocked tile is marked, and the check mark is off.
- Every building with a road problem has the button, a port, a warehouse or a building site too.
- A port whose road doesn't reach the town reports it. Today it says nothing, and goods brought home by ship pile up there. A colony port that only loads what stands beside it stays quiet.
- CityCore gains one read-only query that finds the shortest missing link.

Not in this change: the two road bugs (`join-roads-as-drawn`, build that first), lighting the network while the Road tool is armed, and roads that are hard to see in general (#334).

## Capabilities

### New Capabilities
- (none)

### Modified Capabilities
- `warehouses-and-logistics`: a port cut off from the town reports it.
- `road-network`: the missing road link of a building.
- `platform-shells`: "Show me" on the card, the gap view and its bar.

## Impact

- **CityCore:** a new `World+RoadGap.swift` with `World.roadGap(of:)`. It is called on a tap, never in a tick. `World+BuildingIssues.swift` reports cut-off ports. The simulation, saves and balance are unchanged.
- **CityUI:** `InspectorCalloutParts.swift`, `PlacementBar.swift`, a new `GameSession+RoadGap.swift`, about 12 texts in English and German.
- **CityRender2D:** one overlay layer for lit roads and ghosts.
- **design/web:** `Inspector`, `PlacementBar`, `GameScreen`.
- **Dependencies, build tools:** none.
- **Sizes:** core PR about 250 lines, UI PR about 380 lines, plus tests.
- **Canvas:** [Citybuilder first hour fixes](https://claude.ai/artifact/Qq9F8deEzXtXGaUnfTjLbu), option A, approved by the orchestrator on 2026-12-25 with three conditions, all part of this change: the bar names what blocks, every building with a road problem has the button, and the gap is readable in snow and at night. A comment by the owner on the canvas overrides this.
