## Context

The game has ports, shipyards, ships, routes and an archipelago map, and no reason to use them. Every island grows every crop. New games start on a single island. A route takes at least 21 taps on an iPhone, counted from the code: More, Routes, New Route, two ports, five taps for the load, five for the unload, Commit, More, Routes, Assign ship and Done, plus the taps that open and close each stop, and one more for every water stop around land.

On the archipelago map the player already owns more than one town center. On Normal those are the home island in the middle, the smallest island in the south-west, and the one in the north-east. Nothing has to be settled, so a second island is there from the first minute.

The canvas [Citybuilder: a reason to sail](https://claude.ai/artifact/3QRYCMAC36bYP4JNG254e4) holds the boards this design refers to by name.

## Goals / Non-Goals

**Goals**
- Four of five fresh testers have a working route within an hour and can say why they built it.
- Every step works with one thumb on an iPhone in portrait.
- A player who never sails is slower, never stuck, and not nagged.
- Old saves, single-island games, scenarios and campaign chapters play exactly as today.

**Non-Goals**
- Soil, ore, generated maps, settling islands, new goods, a fourth tier, war, rival ships.
- Undoing a placement. It helps on every map and touches none of the code here, so it is its own small PR for #410.
- A smarter route editor. Today's editor stays for routes with several stops and for trade with rivals.
- Tapping a ship on the map. The list and "Follow ship" find ships; a tap target on a moving sprite needs its own hit test and callout.

## Decisions

### D1. One flag says "island game"

`World.isIslandGame: Bool`, decoded as false when missing. `World.newGame(…, islandGame: Bool = false)` sets it, and only `NewGameDialogViewModel` passes true, for a sandbox archipelago. Every rule of this change reads the flag. So the test worlds, the determinism fixture, `UITestSeed`, the chapters and Island Rivalry stay byte-equal, and one test can prove it. A debug launch flag, `-uiTestIslandGame`, starts one before New Game does.

Alternative: #439's `IslandProfile` on every island, with a flag `everyGarden` in each. Rejected for this milestone: the profile's other values are soil and ore, which are out of scope, and a per-island flag that is equal on every island is one flag. When soil comes, the profile can be added beside it.

### D2. What this keeps of #439, and what changes in #439 and #440

Kept from #439: climate decides where gardens grow; the home island gets the climate the player's luxury does not grow in; the smallest other island with a town center gets the other one; the finished luxury can be imported at 200%; saves without the new field keep today's rules; no version bump.

Changed or dropped:

| #439 | Here | Why |
|---|---|---|
| All archipelago games, scenarios included | New sandbox island games only | Decided: only new island games change |
| Import of 12 a season | @CAP@ a season, and D6 | 12 would carry a merchant quarter; see "What was measured" |
| `IslandProfile` per island | One flag (D1) | Nothing else in the profile is used yet |
| Climate in the status pill and a line in the stocks tray | Dropped | "Tropical island" gives the player nothing to do. The refusal, the tile and the house name the island instead |
| "Hop garden needs a temperate island." | "Hops don't grow here. They grow on Kelpwall." | Says where to go |
| Rivals leave the colony free: new seating rule | A test only | On today's map no rival takes the smallest island at any difficulty. The rule matters only when a map has fewer than five islands, which is #440's second milestone |
| A scripted player that sails: M3 | In this change, section 6 | Without it no sweep shows that sailing pays |

**Changes #439 needs** (proposed, not made): remove M1 and D6, D7, D8's M1 rows and D11 from it; start from the flag and the climates of this change; keep M2 (soil, ore) and M4 as they are, after this milestone has been played. Its `world-terrain` text for "Climate band metadata" and "Home and colony islands" must be rebased on this change's.

**Changes #440 needs** (proposed, not made):
- Its M1 (generated single islands) does not touch this change and can land before or after. It must keep the seed-0 archipelago as it is, and its random seed must not apply to Islands until M2.
- Its M2 (generated archipelagos) must accept a map only when the home island passes "Home town near the coast" on it, and must take over the rule for maps with few islands: `min(rivalCount, islands − 2)` rivals, never on the colony.
- Its validator checks a port site "near every town center". For the home island of an island game the bound is 10 road tiles.
- Its order note (#440 M1, #439 M1, #440 M2) becomes: this change, then #440 M1 and M2 in either order with #439 M2.

### D3. The coastal start

`townCenterSite(on:)` gets a second search that runs first for the home island of an island game: the same candidates and the same fairness test, ordered by distance to a point 9 tiles inland on the line to the colony, and filtered to sites whose ring is at most 10 road tiles from a tile beside a port site. The set of near tiles comes from one breadth-first search outward from all port sites, so the search stays linear. The grove and the starter mine site follow the new anchor with no change.

Measured on 20 seeds: 0 to 9 road tiles to a home port, against 23 to 43 today. Moving the target without the filter left some seeds at 21 to 26.

Cost: the town has water on one side, so there is less room. The scripted player's first merchant came at minute 16.0 to 18.5 on the coast and at 15.5 to 17.5 inland.

### D4. What the game starts with

Seafaring known, one ship at anchor, and at least 40 wood and 20 planks on the colony.

- **Seafaring** costs 60 research, which is a wait without a decision, on a tree the new player has not opened yet.
- **The ship** saves $350, 12 wood, 8 planks and then 20 wood and 10 planks for the hull. A shipyard also keeps building hulls and empties the town's stores, which a first-hour player should not meet.
- **The colony's wood and planks** make the ship useful at once, not only when beer is wanted. They pay for the colony's port (8 wood, 6 planks) and two gardens (4 wood), and about 28 wood and 14 planks are left. The home market sells only 10 of each a season, so the first trip is worth making as soon as both ports stand. The one-tap route offers wood and planks because it offers what the island has.

That early use is an estimate. The scripted player had its colony stock from the start but was only told to sail once Cultivation was known. Task 6.4 measures it.

If no route exists by the end of year 3 (minute 12), one banner says that the ship is still at anchor and what the colony has to fetch. It does not count as the house's question, which comes later and gives the stronger reason. So a player who does not care for the sea sees two banners in a whole game.

### D5. Hops, brewed at home

The colony grows the raw crop, and home brews it. Hops go from the garden to the nearest store, which is the port beside it, so they wait where the ship loads. Beer made on the colony goes to the colony's town center first and reaches the port only when that is full. @GOODPULL@

The one-tap route offers whatever the island has, so a player who builds the brewery there can still ship beer.

### D6. The import, and a house's first luxury

@IMPORT@

### D7. "Bring hops home" is one command

`bringHome(port:good:)` runs at a tick boundary like every command, so a replay and a save give the same route. It finds the home port, the sea path and the free ship itself. The UI asks a pure query, `World.homeOffer(from:)`, for the goods and for what stands in the way, so the button and the command cannot disagree: both use the same function.

**Sea path.** A* over water tiles with integer costs, then the path is pulled straight: a stop stays only where the straight line would cross land by the validator's own sampling. On today's map it took 0.1 to 0.2 ms and needed no stop in between (scripted route, 5 seeds). The route runs there and back over the same stops, because `validate(route:)` does not check the line from the last stop to the first, and a ship would cut across land.

**One ship, several goods.** A second good from the same port joins the same route and shares the hold. Otherwise the second tap would end in "Your ships are all busy".

**Options on the canvas:** A, from the other island's port (2 taps, recommended); B, from the brewery that waits (2 taps; needs a brewery first, sends the same command, can follow later); C, from a map of the islands (4 taps, a new screen). With A the player stands where the hops lie, and the button names them.

**What stays of the detailed editor:** all of it, behind "Plan a route yourself". Once a player edits a one-tap route there, it counts as theirs, and a later one-tap order does not touch it.

### D8. The house asks, once

The house is the one that knows: a full citizen house that lacks only the luxury. `World.luxuryWish` is a pure query. Whether it was asked is stored in the save, or a reload would ask again. "Not now", the close button and 20 seconds of silence are the same answer. The wish then stays as the first row of "Ships & islands", with the same button. There is no badge, and the question never comes back.

The sailing steps replace the First steps card in the same place and reuse its view, so there is never a second card. They follow the world, like First steps, so a player who builds in another order is never told to undo it.

### D9. "Ships & islands"

It takes the place of the Routes sheet: islands, then ships with their routes, then "Plan a route yourself". On an iPhone in portrait the island's name in the top row opens it. The approved phone HUD says that the top row holds no controls, so this needs the owner's yes, which the canvas asks for. If the answer is no, the list opens from More, one tap further away; nothing else changes.

### D10. The default comes last

Making Islands the default is a two-line PR after everything else. It waits for the readings in "Performance".

## What was measured, and what is only an estimate

A throwaway scripted player in CityCore on Linux, never committed: Normal, a careful build order, one bot turn every 5 seconds of game time. The minutes are game minutes at 1×.

@MEASURED@

**Estimates**
- A new player is slower than the script. The script had its first merchant at minute 16 to 18, so the house's question should reach a newcomer between minute 25 and 40. The playtest decides this, not the script.
- A newcomer needs 5 to 10 minutes from "Show me" to the first hops at home. The script needed about half a minute of building and 20 seconds of sailing.
- Not measured: Easy and Hard, the other three cultures (their chains have the same costs and speeds), players who start in a later age, frame rates, and anything on an iPhone.

## Performance

The archipelago map is 300 by 300 tiles against 96 by 96, almost ten times the area, and it simulates up to three rivals. New players would meet that by default.

| Risk | How to measure it |
|---|---|
| Each frame reads a `WorldSnapshot`; copying it may grow with the map | Time per snapshot on a Mac, for a new and a year-5 game on both maps (the orchestrator has this started after 0.2.15) |
| Rivals add buildings, carriers and pathfinding to each tick | `lastTickNanos` at year 5 on both maps, 1× and 5×; a tick must stay under 5 ms on the slowest iPhone |
| Terrain of 90,000 tiles: memory, load time and the first frame | Peak memory and time from Start to the first frame |
| Saves are larger, and iCloud syncs them | File size and save time at year 5 |
| Heat and battery on a real iPhone | 20 minutes of play, then the frame rate again |

**Gate for the default:** on the owner's iPhone an island game at year 5 pans at the screen's rate at 1×, shows no hitch longer than 100 ms while a ship is followed, and does not get slower over 20 minutes. If it fails, "One island" stays the default, and Islands stays one tap away.

## Risks / Trade-offs

- **[A newcomer never gets to a ready citizen house]** Merchants also need bread, tools and cloth. → The question must not be the only way: the idle ship speaks up at the end of year 3, and wood and planks give the first trip a use. If testers still arrive too late, ask when the first house becomes citizens.
- **[The mine site is built over]** The near mine site is a small rock that a player can build around or cover before Mining is known, and then there are no tools and no merchants. The scripted player did this on every seed until told not to. This is a risk today as well. → Not fixed here; it needs its own issue. The playtest notes it.
- **[Rivals and sailing together are much for a first game]** Two rivals on Normal is today's default for the archipelago. → Keep it; they start on other islands and never attack. The playtest asks what the tester thought of them.
- **[The import stops the wish]** A player who buys enough never sails. → D6.
- **[Three iPhone changes meet in the same views]** → The UI PRs start after `phone-thumb-bar` PR 3 and PR 4b are merged.

## Migration Plan

Additive. Two optional keys in the save, no version bump. A build from before this change that opens an island game plays it as a normal archipelago. To roll back, New Game stops asking for island games; games already started keep their flag and their rules.

## Open Questions

- The owner's decision on the five points of the canvas.
- Whether the frame rate allows the default (D10).
