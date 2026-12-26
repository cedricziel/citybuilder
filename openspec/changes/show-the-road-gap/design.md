## Context

`World.buildingIssues()` reports `noRoad`, `noRouteToStorage` and `noRoadToMarket`. `InspectorView` shows each as a red notice (`ProblemAlert`). `World.siteRejection(of: .road, at:)` says where a road may go. `World+RoadSteps.swift` already searches over free tiles and is a model for the new query. On the phone, the callout stands beside the building; the docked callout of `phone-thumb-bar` is not built yet.

## Goals / Non-Goals

**Goals:** the player sees the gap without looking for it, knows the price, and closes it with one tap.

**Non-Goals:** a road planner between any two points, choosing between several routes, showing gaps that no building complains about.

## Options on the canvas

- **A, "Show me" (recommended).** The card closes, the camera goes to the gap, the bar holds price, cross and check mark. Two taps from the notice to a working road.
- **B, "Build 2 road tiles · $10" on the card.** One tap, but on a phone the card covers the tiles, so the player pays for something unseen, and learns nothing about roads.
- **C, the Road tool lights the network.** Helpful while drawing, but only for a player who already suspects the road. It doesn't close the gap.

A is built here. C can follow on its own, with A's overlay.

## Decisions

### D1: The query

`World.roadGap(of: EntityID) -> RoadGap?` returns `tiles` (missing, in order from the building's side), `ownRoad` (the road the building is on, may be empty), `joinedRoad` (the network it has to reach), `target` (the store's or hub's ID and kind) and `cost`. It also returns `blocked`, the tiles of the way on which a road is refused, each with its `PlacementRejection`. It returns nil for a building without a road problem: one with a road issue, or one in `roadDisconnectedBuildings`, so a port, a warehouse, a fire watch and a building site count.

One search runs over the building's island, ordering ways by refused tiles, then missing tiles, then all tiles, so a way without refused tiles always comes first:

- **Start:** every own road tile in the components beside the building, and, for `noRoad`, the free tiles around its footprint.
- **Step:** an own road tile costs 0. A free tile where a road may be placed costs 1. Everything else is closed. Money is no part of the search.
- **Closed way:** when no free way of 60 tiles or fewer exists, the way may cross refused tiles. They are `blocked`. Another town's island is never crossed.
- **Goal:** for producers, a road tile in a component with an operational store of the player. For houses, a road tile in a component with a market hub. For any other building without a road: the nearest component with another operational store of the player. The free tiles beside an operational port without a road are goals too, next to those networks, and the cheapest way wins: joined to the port, a building has a store, and the port then reports that the town is not reached. No other roadless store counts, because a building led to a cut-off warehouse would look connected and still not feed the town. Only stores and hubs on the building's island count. Water has no island, so a way may name it as refused, but a channel that splits the land leaves the store on another island and nothing to link to. A roadless port counts only a town center, marketplace or warehouse, as in D1a. If that component exists but the house would be out of the hub's radius, the notice after building is `noMarketInReach`, which has its own text.
- **Ties:** fewest missing tiles, then fewest road tiles in all, then the lowest `y`, then the lowest `x`.
- **Limit:** 60 tiles. Beyond that the bar reads "Too far away".

If no component beside a store exists yet (a town center without a road), the goal is a free tile beside the store.

- *Alternative: straight-line distance between the two nearest road tiles.* It runs through houses and water. Rejected.
- *Alternative: carry the gap in every snapshot.* It would run each tick for a view that is seldom open. Rejected.

### D1a: The cut-off port

`buildingIssues` skips ports today, because they have no recipe. A port that is operational, has a road and shares its island with a town center, marketplace or warehouse of the player's reports `noRouteToStorage` when no road beside it is in the component of one of those. The text "Its road doesn't reach a warehouse, marketplace or the town center" already fits. The goal of its link is the nearest such component.

A port without any road keeps the "No road" notice it has today. If its island holds no such store, there is nothing to link to, so the card shows no button.

- *Alternative: report every port whose road reaches no other building.* Colony ports would raise false alarms. Rejected.

The report also drives the status icon over the port and the one-time problem hint, which is wanted.

### D2: The gap view is a pending placement

The session holds a `PendingRoadGap` in the place of a pending building, so the bar, its safe targets, the second-tap shield, the panels that step aside and the back gesture come for free. The arrows and the picture's tray don't show. The world goes on meanwhile. After each tick with a change to roads or buildings the session asks the query again. If the gap has closed, the view leaves without a word.

### D3: One command per tile, one undo step

The check mark enqueues the tiles as roads in order inside one drag undo step, as a road drag does. If the money no longer suffices at that moment, nothing is built and the reason shows.

### D4: Drawing

One overlay layer above buildings, trees, the night tint and the snow, below the status icons:

- joined road: warm light along the road (`#ffd77a`, 60 %), with a soft edge;
- the building's own road: white, 50 %;
- missing tiles: blue ghosts (`#48b8ff`) with a dashed white edge and a dark line outside it, so they differ by shape as well as by colour, and the edge holds on snow as well as on grass;
- blocked tiles: red ghosts with a white cross.

The layer takes no night tint and no snow. The canvas shows it on autumn grass, on snow by day and on snow at night.

The camera glides over 0.35 seconds so all missing tiles and both road ends lie between the top bar and the placement bar, at the current zoom if they fit, else zoomed out. When they do not fit even at the smallest zoom, the camera stands on the building's end of the gap, and the player pans along the ghosts; the bar still gives the number of tiles and the cost. With Reduce Motion it cuts.

### D5: Texts

| Key | English | German |
|---|---|---|
| `roadGap.show` | Show me | Zeig es mir |
| `roadGap.missing.one` / `.many` | 1 tile missing / %lld tiles missing | 1 Feld fehlt / %lld Felder fehlen |
| `roadGap.to.townCenter` | to the town center | bis zum Rathaus |
| `roadGap.to.warehouse` | to the warehouse | bis zum Lagerhaus |
| `roadGap.to.marketplace` | to the marketplace | bis zum Marktplatz |
| `roadGap.to.port` | to the port | bis zum Hafen |
| `roadGap.to.granary` | to the granary | bis zum Kornspeicher |
| `roadGap.build` | Build | Bauen |
| `roadGap.blocked` | The way is blocked | Der Weg ist versperrt |
| `roadGap.tooFar` | Too far away | Zu weit weg |
| `a11y.roadGap` | %1$@ %2$@, %3$@ | %1$@ %2$@, %3$@ |

The reasons exist: "Tile occupied", "Can't build on water", "Not enough money". "Road built · N tiles · $N" and "Undo" exist. A text wraps instead of being cut off; the bar grows upwards.

## Determinism

The query reads the world and changes nothing. It iterates tiles in `y`, `x` order, never a set. The tiles are placed by ordinary commands, so replays and saves are unaffected.

## Risks / Trade-offs

- [The link is legal but not the one the player wants] → it is drawn before it is paid for, and undo takes it back in one tap.
- [Search time on a large island] → it runs once per tap and after changes while open. Aim for under 5 ms on the largest map. A test fails above 10 ms in a release build and 250 ms in a debug build, which CI runs. The phone is not measured yet; the UI work measures it.
- [A tile is built on between showing and confirming] → D2 asks again after changes; D3 checks once more.
- [iPad, Mac and Apple TV have no placement bar] → the gap view brings the same bar there, centred at the bottom at the landscape width, with the same texts and VoiceOver element. Return builds and Esc cancels on the Mac. Apple TV focuses the check mark, or the cross when the check is disabled, and Menu cancels.
