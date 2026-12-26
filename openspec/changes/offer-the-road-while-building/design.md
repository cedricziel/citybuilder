## Context

`World.roadGap(of:)` finds the missing tiles for a building that stands. `PendingRoadGap` shows them in the placement bar's place, and `RoadGapCache` keeps the last search. The placement bar has a red line for a refusal and an amber one for materials it waits for. `SailingNotes` queues the parchment note cards. `noteBuildingProblems` raises one banner per problem text and session.

## Goals / Non-Goals

**Goals:** the player learns about the road before paying, closes the gap with one tap right after, and no building stays idle unnoticed.

**Non-Goals:** choosing between ways, a road search for a building that is not placed, and forcing a road.

## Options on the canvas

- **A, only the line.** Says it, but every building still needs three taps to connect.
- **B, the line, then the gap view (approved).** Reuses the view the player called the best thing in the game. The price is seen before it is paid, and the cross says no.
- **C, one check mark lays both.** One tap fewer, but it spends money nobody asked for and needs the road search at every move of the building.

## Decisions

### D1: Precondition, the way to a port

Today `roadGap(of:)` offers only ways to road networks that already touch a store. In the playtest, a garden stood beside a finished port that had no road yet. The way offered was 17 tiles long and led to the town center.

The fix ships in 0.3: the free tiles beside a finished port of the player's without a road are goals too, also when other stores have roads. This holds for ports only. A farm led to a cut-off warehouse would look connected and still not feed the town, and nothing would say so. A cut-off port reports itself, and its own "Show me" leads on.

### D2: The line asks two cheap questions

`World.roadAccess(for: BuildingKind, at: TileCoordinate) -> RoadAccess?` answers `.none`, `.cutOff` or `.joined`, and nil for a kind that needs no road.

1. **Is a road beside the footprint?** It looks at the tiles around the footprint, about 8 to 14 of them.
2. **Which network is it?** It reads the label of that road tile and looks it up in the set of networks beside the stores the kind needs: market hubs for a house, any store for a producer, and for a port the kinds it must reach. Any other kind, such as a fire watch or a warehouse, is `.joined` beside any road, because its card reports no missing route and the line must never claim what the card doesn't.

`RoadGraph.componentLabels()` is already kept until the roads change, and so are the roads beside each store. So a call costs one walk around the footprint, one pass over the buildings for the stores, and a few lookups. It never runs `RoadGapSearch`, and the session asks only when kind, anchor, roads or buildings change, not per frame.

`accessRoads(anchor:footprint:)` keeps an entry for every anchor it is asked about. A drag would fill that store with places nobody builds on, so the query walks the tiles without it.

The kinds that need a road are those `roadDisconnectedBuildings` and `buildingIssues` report. Both the notice and the line read one list, so they can't drift apart. #754 takes the forester off it.

- *Alternative: `roadGap` for the pending building.* Several milliseconds at each step of a drag, for a number the line does not show. Rejected.

### D3: The bar's lines

The road line is amber like the line for materials, with a road icon, because the building may be placed. When both apply, the road line stands above. A refusal is red and hides both. The buttons do not move when a line comes or goes; the bar grows upwards, as it does today.

A kind that needs a road, on an island where nothing exists to link to, still shows the line: its card will say the same.

### D4: The view opens after the check mark

`confirmPendingPlacement` notes the anchor. When a building of the player's stands there after a later tick, the session asks `roadGap(of:)` once. With a way that is open and affordable, it sets `PendingRoadGap` with `isOffered = true`, which adds the line "Next: its road" on top of the bar. That line is blue (white on `#1D4F74`), as on the canvas: it names the next step, and nothing is wrong. Everything else is the view of today, with the same shield against a second tap.

- **Paused:** the building stands only after time runs, so the view opens then. The line before the check mark works while paused.
- **No way, blocked or not affordable:** the view does not open.
- **The cross:** the building stays, and the session sets a flag that keeps the view away. Closing the tray clears it. Without a tray, the flag goes when the build tool is put down.
- **After either button:** the tray comes back as it does after any placement.
- **Undo while it is open:** the building is gone, so `roadGap` is nil and the view leaves, as today.
- **iPad, Mac, Apple TV:** it does not open by itself. A narrow iPad window that uses the iPhone layout counts as iPhone.

### D5: The note card

`problemsSeen` already knows since when a building has had its problem. A building whose road problem has stood for 600 ticks, one season, and for which `roadGap` finds a way, gets a note in the `SailingNotes` queue. Farms come first, then the building that has waited longest. A building is named once per session, and two such cards are at least 600 ticks apart.

"Show me" opens the gap view. The note is written when it shows, so it is dropped if the road has been built meanwhile. A sailing note that waits goes first, since each of those comes once per game.

`noteBuildingProblems` skips road problems from then on. Other problems keep their banner.

A loaded save starts counting when it loads. That is one minute of play at normal speed.

### D6: Texts

| Key | English | German |
|---|---|---|
| `placement.bar.noRoad` | No road here yet. It won't work without one. | Noch keine Straße. Ohne sie geht hier nichts. |
| `placement.bar.cutOff` | This road doesn't reach the town center. | Diese Straße erreicht das Rathaus nicht. |
| `roadGap.next` | Next: its road | Als Nächstes: die Straße |
| `note.idle.title` | %@ stands idle | %@ steht still |
| `note.idle.farm` | Without a road, its food never reaches the town. | Ohne Straße kommt seine Nahrung nie in der Stadt an. |
| `note.idle.text` | There is no road. Without one, nothing gets in or out. | Es gibt keine Straße. So kommt nichts hinein und nichts heraus. |
| `note.idle.cutOff` | Its road doesn't reach the town. Nothing gets in or out. | Die Straße erreicht die Stadt nicht. So kommt nichts hinein und nichts heraus. |

"Show me" is `roadGap.show`. The title leaves out "This" and "Dieser", because German needs a different word for each building's gender. The canvas shows the title in this form.

`note.idle.cutOff` is used for a building whose road is joined to no store. For a farm it takes the place of `note.idle.farm`.

## Determinism

The query reads the world and changes nothing. Roads and buildings are placed by ordinary commands. Flags and timers are session state.

## Risks / Trade-offs

- [A player who lays roads their own way is interrupted] → one cross per open tray, and the line alone after that.
- [The way offered is not the one the player wants] → it is drawn before it is paid for, and one undo takes it back.
- [Two amber lines make the bar taller on a small iPhone] → 28 points more, drawn on the canvas in German. The pending building stays above the bar, as `phone-thumb-bar` asks.
