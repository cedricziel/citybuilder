## Context

Everything on the map today is terrain or a `Building`. `World.buildings` holds them by ID, and `occupiedTiles` says which building stands on a tile. A road is a building too.

The canvas was approved by the orchestrator on 2026-12-29: look B, a Decor section, avenues with one finger, "the town answers", the eight pieces and their prices. The owner can still comment there, and a comment wins.

## Goals / Non-Goals

**Goals:** a rich town has something beautiful to spend on; trying things out is free; a town with hundreds of pieces saves, runs and draws like one without.

**Non-Goals:** a bonus or a chore; using up a fast-growing town's money; carts on paving; walls.

## Decisions

### D1: A layer of their own

| | Eight more building kinds | **A layer beside the buildings (chosen)** |
|---|---|---|
| Save | About 320 bytes a piece, as for a road without its links (measured in `v12_archipelago_hops.json`): 200 pieces are 64 KB | About 8 bytes a piece: 200 pieces are about 2 KB |
| Tick | 63 loops in CityCore go over all buildings, and each piece would be in every one | No system goes over the layer |
| Paving under a lamp | Not possible: one building per tile | Two entries on one tile |
| Rules | Fire, statistics, demolish, inspector, warnings and the building list each need an exception | Exceptions are not needed; what decorations do is written down once |
| Cost | Little new code, many exceptions | One new type, two commands, one more render pass |

`World.decorations` is an optional `DecorationLayer`, nil until the first piece. It holds the anchor tiles of each kind, in row order. Two things are worked out from that and are not saved: which piece covers a tile, and which tiles are taken. Everything else about a piece follows from its tile and its neighbours: the joined shape, the tree's shape and the way a bench faces. So it is not stored.

**The framework-free rule:** the layer is Foundation-only code in CityCore. Pictures, light and people are in CityRender2D.

### D2: One question for "is this tile taken?"

About 15 places in CityCore ask `occupiedTiles[tile] == nil`: placement, lumberjacks, foresters, road offers, start sites and the rivals' plan among them. They all move to `World.isTaken(_:)`, which asks the buildings first and then the layer. While the layer is empty the answer costs nothing extra.

Rejected: writing decorations into `occupiedTiles` under a reserved ID. All callers would work at once, but an older build would drop the layer and keep the taken tiles. The player could never build there again.

### D3: Where a piece may stand

- On free land of the player's own islands: grass, beach and forest. Not on water, and not on rock, which stays free for mines (`rockKeptForMines`).
- One piece per tile. The fountain takes 2 × 2.
- Lamp, bench, statue and fountain may also stand on paving, and paving may be laid under them later. The paving stays when they go. Tree, hedge and flower bed need soil.
- On a forest tile the wild trees make way as they do for a building, and are back when the piece is removed.
- A building or a road can't be placed on a piece. It says so, like today: something stands there. Rejected: clearing pieces under a new building by itself. A slip of the finger would take away a garden without a word.

### D4: Paving is not a road

People may walk on paving. Carts, porters, watchmen and every road check use `RoadGraph`, and paving never enters it. A house beside paving alone still asks for a road.

The canvas shows a square laid over the road to the temple. Under this rule that would cut the road. So the road stays and runs through the square:

- A road that touches paving, also at a corner, is drawn with the cobbled surface that roads at the town center already have. No new art, and carts keep a way that the player can see.
- A road never draws an arm into paving, so the picture doesn't promise a way for carts.
- The paving is drawn under such a road tile as well. A road is only half a tile wide, so without this a strip of grass parts it from the square. It uses the same 16 paving sprites and changes nothing in the rules: the tile holds a road and no piece.
- Paving has no edge stones towards a road or the town center, so the square looks like one surface.

Rejected: paving on top of a road tile, with the road kept below. It looks more even, but the player couldn't see where carts can go, and removing it would need two steps.

In the town on the canvas this means 20 paving tiles instead of 24, and $2,265 instead of $2,305.

### D5: Planted trees and the forest

A planted tree is a piece, not terrain. Lumberjacks look for forest tiles that are not taken, and foresters for grass that is not taken. With D2 both leave every piece alone, and nothing else is needed. The counts "trees in reach" and "open grass in reach" leave those tiles out as well, so the player sees what a garden costs a forester before placing one.

Old forest on settled islands (`settle-a-new-island` D5) grows back only on open grass. A piece counts as something standing there.

### D6: Fire

Decorations don't catch fire, don't spread it and don't burn down. Fires go over buildings only. A fire spreads to buildings that touch, so a tile with a hedge between two houses keeps them apart just as an empty tile does. When the house beside it burns down, the garden stays.

Rejected: burning gardens. The player would lose money and work through nothing they did, and would have to repair decorations. That is the chore we ruled out.

### D7: Rivals

Rivals never place decorations. The command has no rival form, unlike `place` and `rivalPlace`, and it refuses tiles that are not the player's land. The rivals' plans read `isTaken`, and decorations never stand on their islands. So rival towns play as before.

### D8: All the money back, without a loophole

| Try | Result |
|---|---|
| Place and remove, again and again | Exactly zero. A piece costs money only, and its price is the same at every difficulty, culture and age. |
| Undo, then remove | Undo takes the piece away, so nothing is left to remove. Removing ends the offer, as demolishing does. |
| Use a piece to get a building's full price back | Not possible. Decorations are not a `BuildingKind`, and `demolitionRefund` stays as it is: half. |
| Park money in statues | It earns nothing there. Taking it out before a bankruptcy is fair: it is the player's own money. |
| Reach a treasury goal by removing | Allowed. The money was in the till before. |
| Place when bankrupt | No. Commands stop after game over. |

The refund is today's price of the kind, and the layer keeps no price per piece. If a later version raises a price, pieces from before give back the new one, once. A PR that changes a price has to say so.

### D9: Two commands

- `decorate(kind, at: [tiles])` places a whole row in one tick. It takes the tiles in order, leaves out those that are not allowed, and stops at the first piece that the till can't pay.
- `clearDecorations(at: [tiles], all: Bool)` removes what stands there and pays back in full. A tap takes the top piece, and the next tap the paving below. A drag takes both. Any tile of a fountain means the fountain.

One command per row, not one per tile, because the row is only known when the finger lifts. Pieces stand at once, without a building time.

### D10: Undo

The offer of `add-placement-undo` gets a second form: the pieces of one `decorate` command. The shell opens the step as it does for a road, so one tap or one row is one step.

- Undo removes the pieces and pays back what they cost. The paving under them stays.
- The offer ends as in `add-placement-undo` D2, at the next placement, demolish or removal and after 300 ticks. Goods and fire can't end it, because pieces have neither.
- Undo is all or nothing: if one piece of the row is gone, there is no offer.
- Removing can't be undone. It costs nothing to place the row again.
- Saves don't hold the offer, as today.

### D11: Old saves, and older builds

- An old save has no `decorations` key and loads with none. The save version stays 12.
- A town without decorations writes no key, so its save is the same to the byte.
- Loading checks that every piece is on the map, as it does for buildings, and works out the taken tiles again.
- **An older build opens a town with decorations but doesn't know them.** It shows the town without them, and if it saves, they are gone with their money. The tiles are free, so nothing is stuck. The release notes ask players to update every device first.
- A row that still waits for its tick is saved in the queue like any new command. An older build can't read that one save. It happens only within a tenth of a second or while the game is paused.

Rejected: save version 13. Older builds would then refuse every town, also those without a single tree.

### D12: Drawing hundreds of pieces

- One node per piece, and only for those on screen. In winter the piece swaps its picture for its winter twin, like a road, instead of wearing a second node.
- The pass over the layer runs when the layer, the view or the season changes, not when a building does. Buildings change on many ticks, decorations only by the player's hand.
- Paving lies flat with the roads. Everything else sorts with the buildings by depth.
- Decorations have an atlas for summer and one for winter. The winter one is loaded and let go like the snow art. The app projects list both atlases only from PR 4 on, so the art of PRs 2 and 3 adds nothing to the apps.
- Lamps share one light texture above the night shade.
- Pieces don't wear the grass around them, so placing one doesn't redraw the ground.

**The limit:** 500 pieces in the town, 300 of them on screen at the widest zoom, on the baseline iPad. The time per frame stays within 16.7 ms at the 95th percentile. The PR names frame time and draw calls with and without them. If the limit breaks, paving is baked into one picture per area first, because it is the most common piece and never moves.

**In the tick:** 500 pieces cost at most 2% more CPU time per tick, measured with `meanTickCPUNanoseconds`, and the save grows by less than 10 KB.

### D13: Placing, removing and texts

**Rows.** A drag that starts on a road plants both sides of it. One that starts on open land gives one row. Trees and lamps stand on every second tile, the other small pieces on every tile. Paving fills the rectangle between start and end. While the finger moves, the pieces show see-through with count and price, and they are placed when it lifts. A second finger or the system taking the drag away places nothing. Taken tiles are left out without a message. Statue and fountain show first and wait for the tick, like a building.

**Removing.** The Demolish tool. A single piece goes at once on every device, because nothing is lost. A row follows the rule for roads: the iPhone marks it and asks once when the finger lifts, the other devices remove what the pointer crosses. On iPhone one question covers roads and pieces in the same drag.

**The bar at 375 points.** Pause and Speed keep their place and their 51.8 points. The other five share the rest, each as wide as its word needs, at least 40 points, and at the full height.

| Where | English | German |
|---|---|---|
| Section | Decor | Deko |
| Pieces | Paving, Tree, Hedge, Flower bed, Lamp, Bench, Statue, Fountain | Pflaster, Baum, Hecke, Beet, Laterne, Bank, Statue, Brunnen |
| At the finger | 6 trees · $150 | 6 Bäume · $150 |
| | 4 trees · that's all your money | 4 Bäume · mehr Geld ist nicht da |
| Undo pill | 6 trees planted · $150 | 6 Bäume gepflanzt · $150 |
| | Statue placed · $600 | Statue aufgestellt · $600 |
| Removal | Remove 6 trees? | 6 Bäume entfernen? |
| | Remove 9 decorations? | 9 Verzierungen entfernen? |
| | Remove 6 decorations and 3 road tiles? | 6 Verzierungen und 3 Straßenfelder entfernen? |
| Pieces only | You get all %@ back. | Du bekommst die ganzen %@ zurück. |
| With roads | You get %@ back. | Du bekommst %@ zurück. |
| | Keep / Remove | Behalten / Entfernen |
| Refused | Trees need soil. Remove the paving first. | Bäume brauchen Erde. Entferne zuerst das Pflaster. |
| House card | They love their street. | Sie lieben ihre Straße. |
| House beside paving only | Carts need a road. Paving is for walking. | Karren brauchen eine Straße. Pflaster ist zum Gehen da. |

### D14: What the town does

All of it is drawn from the snapshot. Nothing is simulated or saved.

- Strollers use paving like a road for their walks. A tile with a piece on it is left out.
- By day, people stand at the fountain and sit on benches: one for every 3 residents within 12 tiles, at most 4 at a fountain, 2 on a bench and 24 on screen. Like the crowd at the town center, their place follows from piece, slot and tick. They are gone at night and below zoom 0.5, and stand still with Reduce Motion.
- Each person at a fountain or on a bench is a stroller of a house within 12 tiles who stopped there, so the town never shows more figures than before. A house gives at most one, and none while it has a single stroller out, so a decorated street doesn't look emptier than a bare one. A town with few houses therefore fills fewer places than its residents alone would.
- At a fountain they stand in the middle of the sides. The flower pots hold the corners, and someone at the far corner would seem to stand on top of the fountain. So the four places form a row that ends at that corner: fewer than four step along it and back, and four stay where they are.
- Where fewer people can stop than there are places, each fountain and bench gets one before any gets a second, so a fountain doesn't leave every bench empty. Sitters don't move.
- A house card says "They love their street." when at least three different kinds stand within 3 tiles of the house. CityCore answers that when the card opens, as it does for the fire watch. The line has no number and no hint about what is missing. Otherwise the player would read it as a task.

**Options on the canvas:** beauty only (the town doesn't notice), the town answers (chosen), and $1 more tax for a house with three pieces. The last one pays back $60 of pieces in 5 minutes. Every house would have to have them, and it adds to the money nobody can spend.

### D15: The first PR that players see

PR 5, the Decor section. PRs 1 to 4 have no button. A debug launch flag puts pieces in a test town for them.

A player who can place must also be able to remove. So the canvas's PR 6 gives some of its work to PR 5: tap to remove, and Undo for one piece. PR 6 keeps the rows, for placing and for removing. `main` can be released after PR 5, but the release note waits for PR 6, because the avenue is what players asked for.

Each culture has its own tree (three shapes), lamp, statue and fountain; where one is missing the northern piece stands. Two differ from the canvas and were accepted: the East Asian statue is a pagoda and its fountain a rock with a pine, so the round rim keeps the four places, and the Middle Eastern statue is a brass sphere of rings.

## Determinism

Both commands apply at a tick boundary, in the order of their tiles. No system reads the layer except through `isTaken`, and nothing goes over a set, so no set order can reach the simulation. The layer is written in row order. The hashes of every game without decorations stay as they are. The town's answers use tick and place, not the world's random numbers.

## Risks / Trade-offs

- [An older build saves the town and the decorations are gone] → release notes; the tiles stay free. The same trade as in `add-placement-undo`, with more to lose.
- [One of the 15 places is missed, and a hut fells under a tree or a house stands on a hedge] → a test that asks each of them with one piece on the tile, and a lint search for `occupiedTiles[` outside `isTaken`.
- [The player takes paving for a road] → the road through a square looks different, no arm leads into paving, and the house card says it in one sentence. A playtest question.
- [Trees hide houses and people] → look B has the smaller crowns, and taps go through to what stands behind.
- [Seven buttons are tight at 375 points] → widths follow the words; checked in both languages and at the largest text of the bar.
- [Hundreds of sprites cost frames] → the limit in D12, measured in PR 4 before players can place any.
- [A forester surrounded by gardens has nothing to do] → its count shows it.
- [All the money back makes the price feel like nothing] → that is meant: beauty should be free to try. The money is still bound while the piece stands.
