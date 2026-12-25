## Context

`anyAdjacentRoad(anchor:footprint:)` (`World+Carriers.swift`) scans the tiles around a footprint and returns the first road tile. It has about 20 callers. `adjacentRoads(anchor:footprint:)` (`World+Porters.swift`) returns all of them; hubs and houses use it. `RoadGraph.componentLabels()` is cached until a road changes.

`IsoWorldScene+Pointer.dispatchDrag` turns pointer reports into tiles that share edges ("A drag paints every tile it crosses"). `GameSession.handleDrag(at:)` enqueues a road on each tile without the refusal check a tap makes.

The first fix has two test layouts. The small one ran as a throwaway test: 0 of 10 planks delivered with the stub, 10 of 10 without. The playtest's own layout is taken from its save; the tester demolished that sawmill before the last save, so its case rests on the saved roads, the shots and the same scan order.

## Goals / Non-Goals

**Goals:** a joined road works and is reported as joined, whatever else touches the building; one drag gives one joined road, or a reason.

**Non-Goals:** choosing the shortest of several joined roads, new road tools, a change to how other tools drag.

## Decisions

### D1: The road that serves, by network

Add `servingRoad(anchor:footprint:where:)`: the first tile of `adjacentRoads` whose component the caller accepts, else the first tile. The callers pass what they want to reach:

| Caller | Accepts |
|---|---|
| Building issues, producers' carriers | components with an operational store of the owner, or with the waiting site |
| Supply carriers | the store's component when asked from the consumer, and the other way round |
| Site delivery, nearest buffer | the component of the carrier's start |
| Fire, orders, home routes, caravans | the component of the other end |

Storage components are computed once per tick, like today in `buildingIssues`, and only when a building touches more than one component.

- *Alternative: treat a building as a bridge between its roads.* Carriers could then walk through houses. Rejected.
- *Alternative: fix only the notice.* The card would turn quiet while the sawmill still delivers nothing. Rejected.
- *Alternative: pick the largest network.* It guesses. A large network without a store would still win. Rejected.

### D2: Equal results where one network touches

`adjacentRoads` MUST return tiles in the scan order of `anyAdjacentRoad`; check that before replacing a caller, because the two walk the footprint in different ways today. With one component beside a building, the first tile is accepted and nothing changes.

### D3: The stroke decides in the session

`GameSession` keeps the tile the current stroke stands on: the last tile it laid, or an own road the finger passed. For each dragged tile:

1. An own road, or a tile already laid in this stroke: the stroke stands there.
2. The first tile a stroke can build: lay it.
3. A tile that shares an edge with where the stroke stands and is allowed: lay it.
4. A tile that touches where the stroke stands only at a corner, because the step between was refused: try the other tile of that corner. If it is allowed, lay it, then this tile.
5. Otherwise lay nothing, and show the refusal once per stop.

"Allowed" is `placementRefusal(.road, at:)`, the check a tap uses, so money counts as well. Commands apply on the next tick, so the check also subtracts what the stroke has already spent and treats its own tiles as roads.

- *Alternative: change the scene's corner rule.* The scene doesn't know what may be built, and demolish shares the rule. Rejected.
- *Alternative: route around obstacles automatically.* Roads would appear where the finger never was. One corner tile is the most a finger can mean. Rejected.

### D4: Framework-free core

D1 is Foundation-only code in CityCore. D3 is session logic in CityUI, testable without a scene.

## Determinism

D1 uses component labels only for equality and keeps scan order, so no set order reaches the simulation. Saves don't change. Fingerprint baselines SHALL stay as they are if no building in those runs touches two networks. If one moves, the PR says which run moved, why, and what the sweeps report.

## Risks / Trade-offs

- [Rival towns grow roads that touch a building on two sides, so sweeps move] → run the balance checks in `tasks.md` before review, not after.
- [More work per tick] → component labels are cached; the second lookup happens only for buildings that touch two or more road tiles of different components. Compare the tick time of the test town before and after.
- [A drag that stops feels stuck] → the refusal shows at once, with the tap's sound and haptic, and the road goes on as soon as the finger is beside it.
