## Context

The game has ports, shipyards, ships, routes and an archipelago map, and no reason to use them. Every island grows every crop. New games start on a single island. A route takes at least 21 taps on an iPhone, counted from the code: More, Routes, New Route, two ports, five taps for the load, five for the unload, Commit, More, Routes, Assign ship and Done, plus the taps that open and close each stop, and one more for every water stop around land.

On the archipelago map the player already owns more than one town center. On Normal those are the home island in the middle, the smallest island in the south-west, and the one in the north-east. Nothing has to be settled, so a second island is there from the first minute.

The canvas [Citybuilder: a reason to sail](https://claude.ai/artifact/3QRYCMAC36bYP4JNG254e4) holds the boards this design refers to by name.

The orchestrator approved all five points of the canvas on 2026-12-24, with option A for the route, and asked for six changes. They are in the boards and in this change: a running route shows where to stop it; a busy ship is no error; the wording of the question; steps that do not care about the order; "Show me" that lands at the shore; option B only as a later shortcut.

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
| Import of 12 a season | A few, by age, and a house takes its first luxury as it moves up (D6) | With today's rule even 6 a season put 68 to 138 residents into merchant houses at once, who then fell back |
| `IslandProfile` per island | One flag (D1) | Nothing else in the profile is used yet |
| Climate in the status pill and a line in the stocks tray | Dropped | "Tropical island" gives the player nothing to do. The refusal, the tile and the house name the island instead |
| "Hop garden needs a temperate island." | "Hops don't grow here. They grow on Kelpwall." | Says where to go |
| Rivals leave the colony free: new seating rule | A test only | On today's map no rival takes the smallest island at any difficulty. The rule matters only when a map has fewer than five islands, which is #440's second milestone |
| A scripted player that sails: M3 | In this change, section 8 | Without it no sweep shows that sailing pays |

A second island can grow the home island's missing crop: on the archipelago the north-east island keeps its generated climate, and on many seeds that lets hops grow there. That is fine, and no rule changes it; players sail where they like. The refusal still names the colony, even when that island is nearer, because the starting ship, its wood and planks and the sailing steps all point at the colony.

**Changes #439 needs** (proposed, not made): remove M1 and D6, D7, D8's M1 rows and D11 from it; start from the flag and the climates of this change; keep M2 (soil, ore) and M4 as they are, after this milestone has been played. Its `world-terrain` text for "Climate band metadata" and "Home and colony islands" must be rebased on this change's.

**Changes #440 needs** (proposed, not made):
- Its M1 (generated single islands) does not touch this change and can land before or after. It must keep the seed-0 archipelago as it is, and its random seed must not apply to Islands until M2.
- Its M2 (generated archipelagos) must accept a map only when the home island passes "Home town near the coast" on it, and must take over the rule for maps with few islands: `min(rivalCount, islands − 2)` rivals, never on the colony.
- Its validator checks a port site "near every town center". For the home island of an island game the bound is 10 road tiles.
- Its order note (#440 M1, #439 M1, #440 M2) becomes: this change, then #440 M1 and M2 in either order with #439 M2.

### D3. The coastal start

`townCenterSite(on:)` gets a second search that runs first for the home island of an island game: the same candidates and the same fairness test, ordered by distance to a point 9 tiles inland on the line to the colony, and filtered to sites whose ring is at most 10 road tiles from a tile beside a port site. The free port sites are listed once; each candidate that passes the cheap room test then runs the bounded road search from its own ring, the same one the mine site uses, and looks for a port site it reaches and does not stand on. The grove and the starter mine site follow the new anchor with no change.

Measured on 20 seeds: 0 to 9 road tiles to a home port, against 23 to 43 today. Moving the target without the filter left some seeds at 21 to 26.

**Known limit.** A town center needs a 5×5 square of grass, and scattered forest leaves the home island few of those. On seeds 0 to 49, Northern European, the town stands a median of 9 tiles from the point inland of the facing coast, more than 20 tiles away on 7 seeds and at most 52; on seed 49 it lands on the side away from the colony. Every seed still has a fair start and a port within ten road tiles, which is what the player needs, so the town does not clear forest. Look at it again if playtests complain.

Cost: the town has water on one side, so there is less room. The scripted player's first merchant came at minute 15.6 to 18.2 on the coast and at 15.5 to 17.5 inland.

### D4. What the game starts with

Seafaring and Cultivation known, one ship at anchor, and at least 40 wood and 20 planks on the colony.

- **Seafaring** (and since D14 Cultivation) is known. It costs 60 research, which is a wait without a decision, on a tree the new player has not opened yet.
- **The ship** saves $350, 12 wood, 8 planks and then 20 wood and 10 planks for the hull. A shipyard also keeps building hulls and empties the town's stores, which a first-hour player should not meet.
- **The colony's wood and planks** pay for the colony's port (8 wood, 6 planks) and two gardens (4 wood), and about 28 wood and 14 planks are left. The one-tap route offers them because it offers what the island has, so the ship has something to carry from the first port on.

**The early trip does not help the town.** The scripted player played five seeds twice for five years: once sailing for wood and planks from minute 8 to 10, once sailing only when hops were wanted, from minute 14 to 16.

| | Sails early for wood | Sails for hops |
|---|---|---|
| Residents at minute 12 | 42, 49, 52, 55, 52 | 42, 50, 50, 52, 54 |
| First merchant, minute | none by 20, 16.0, 15.5, 15.9, 15.8 | 19.6, 15.9, 15.4, 15.8, 15.8 |

The home town has enough wood by then, and the two ports and the ship's trip cost money six minutes sooner. On seed 0 the first merchant came later for it, or the seed was unlucky; one run cannot tell. What the early trip gives is practice: the player has used a ship once before the town needs one. So the ship can be used at once, but nobody has to, and the game does not claim otherwise. A real use in the first ten minutes would need a shortage at home that the colony fills, and that is soil or ore, which is out of scope.

If no route exists by the end of year 3 (minute 12), one banner says that the ship is still at anchor and what the colony has to fetch. It does not count as the house's question, which comes later and gives the stronger reason. So a player who does not care for the sea sees two banners in a whole game.

### D5. Hops, brewed at home

The colony grows the raw crop, and home brews it. Hops go from the garden to the nearest store, which is the port beside it, so they wait where the ship loads. Goods that lie in the town center never reach a port today. So a port with a home route also gathers what the route loads, from every store on its road. Without it "Bring wood home" would sail empty, and so would a route for beer from a brewery that stands nearer to the town center than to the port. For a brewery beside the port it changes nothing: five seeds gave the same results with and without it. It is the one rule here that could be cut, if the button then offers only what the port itself holds or a building beside it makes.

The one-tap route offers whatever the island has, so a player who builds the brewery there can still ship beer. The scripted player did that on four of five seeds and did about as well as with hops (19.3 to 23.7 merchants on average from year 6 to 8). On the fifth it found no site for the brewery beside the port and never sailed. Whether the script or that coast is at fault was not checked.

### D6. The import, and a house's first luxury

**The problem is not the amount.** Today a house moves up when the town center holds one unit of the luxury, whoever takes it. So the first beer lifts every ready house at once. With an import of 6 a season, up to 138 residents were merchants for a moment, and most fell back when the beer was gone. The same happens in today's games with a brewery at home (peaks of 64 to 183). No import amount gives "one house or two" under that rule.

**The rule.** In an island game a house takes its first unit as it moves up. Two beers lift two houses. Without the luxury a ready house's waiting time still counts, so the next beer lifts the next house at once. Market porters keep serving merchants first, as in every game: a beer is left for the next house only once the merchants' houses have theirs. It is a small change to the tier change, it reads naturally, and it makes the import amount mean something. Other games keep today's rule, because they must play as they do. Whether to change it everywhere is a separate question worth its own issue.

**The amount.** The smallest that never leaves a player stuck. The next age opens only at a moment when enough merchants live in the town: 20 for the Renaissance, 40 for steam power, 60 for electricity. That is 3, 5 and 8 full houses at once, and houses also fall back, so the import must be larger than the number of houses.

Before the Renaissance (eight years, seeds 0 to 4):

| Import a season | Merchants, average from year 6 to 8 | Most at once | Renaissance |
|---|---|---|---|
| 2 | 6.7 | 16 | never, on 0 of 5 seeds |
| **3** | **7.6 to 7.8** | **20 to 24** | **5 of 5, minute 21 to 25** |
| 4 | not recorded | 32 to 38 | 5 of 5, minute 21 to 25 |
| 3, and a route with hops | 14.7 to 24.6 | 38 to 107 | 5 of 5, minute 21 to 24 |
| Today's rules, hops at home, on the coast | 12.7 to 29.8 | 62 to 138 | 5 of 5, minute 21 to 25 |

After it (3 a season before the Renaissance, then the number shown; seeds 0 to 4, twelve years):

| Import in the Renaissance | 40 merchants at once |
|---|---|
| 6 | 4 of 5, minute 27 to 33 |
| **7** | **5 of 5, minute 21 to 26** |
| 8 | 5 of 5, minute 21 to 26 |

| Import from then on | 60 merchants at once |
|---|---|
| 9, 10 | never, on 0 of 5 seeds each |
| 12 | 1 of 5 |
| 16 | 2 of 5 |
| 20 | 3 of 5 |
| **24** | **5 of 5, minute 22 to 30** |

So the import is 3 a season before the Renaissance, 7 in it and 24 from the Industrial age on. (`steady-the-merchants` raised the 7 to 10: with enough tools and bread, 7 can leave a town that never sails at 39 merchants.) The limit and the price stand on each age in `packs/ages.yaml`, so section 8 can change them without code. The runs raised it to the third number as soon as 40 merchants lived in the town, not after the research, so the minutes in the last table are too early. Whether the gate opens is what they show.

**Is the player who stays at home clearly slower?** Only while the import is 3. Held at 3, the scripted sailor had two to three times the merchants from year 6 to 8 (14.7 to 24.6 against 7.6 to 7.8). With the import that grows by age the difference goes away: 12.2 to 22.5 on average without a ship and 12.7 to 23.3 with one, both under 3, 7 and 10 a season. The first merchant and the Renaissance come at the same time for both in every run.

So two wishes conflict after the Renaissance. The gates ask for five and eight merchant houses at once, and an import that opens them has to carry a small quarter.

| | Import grows: 3, 7, 24 (chosen) | Import stays at 3 |
|---|---|---|
| A player who never sails | reaches every gate | never gets steam power: at most 24 merchants, the gate asks for 40 |
| What sailing brings after the Renaissance | no more merchants than buying, in these runs | two to three times the merchants |

"Never stuck" was the firm rule, so the import grows. The wish for beer falls into the first hour, when the import is still 3, so the goal of this milestone holds either way. What later ages need is a second reason to sail, and soil and ore are meant to be that.

**The price** is 200%, $32. The scripted player had more than $6,000 by minute 16, so the price does not limit anyone; it only has to stay above every price the luxury sells for ($16 at most), or buying and selling would make money. The market has buttons for 1 and 5. At 3 a season the import is one to three taps a minute at 1×, and at 24 it is five or more. That chore is what the ship takes away. Section 8 counted the taps (below).

**What the scripted sailor showed (section 8).** The first runs left one open question: on seeds 0 and 3 the sailor missed 40 merchants, and the buyer did not. The cause is the script, and neither the first-luxury rule nor the porters.

- Seed 3 was partly a matter of counting. The town had 53 merchants before the Renaissance, and the script counted 40 only after it.
- Seed 0 had 40 merchants in minute 21.8 and entered the Renaissance in minute 22.8. By then it was short of tools: one toolsmith for the whole town, and later no wood for charcoal.
- The first-luxury rule taken back left seed 0 failing. Porters that share the beer evenly made it worse: 8 merchants on average instead of 22.

The scripted town stopped growing its workshops around year 6, because its town plan was full. It also never researched steam power, so the import never grew to 24 and the buyer could not pass 60. Section 8 repaired the script for island games: it builds more of a chain that runs short, looks for sites beyond its plan, and goes on to steam power. Both players got the same repairs.

**Why the gates changed.** Section 8 first asked that the sailor hold 1.5 times the buyer's merchants with the import held at 3, reach 40 and 60 merchants on every seed, and never fall behind on any seed. Those gates measured the script. The same seed and the same player moved by up to 14 merchants between two versions of the script, so a comparison seed by seed mostly shows luck, and 60 merchants fail for want of tools whether or not anyone sails. The four gates below ask what sailing is for. They were agreed after the cause was known and before the last repairs to the script, and did not change after that.

1. Never stuck, on every seed: both players reach the Renaissance, and the buyer has 40 merchants at once within 15 years.
2. Sailing solves the beer, on every seed: of the full citizen houses that lack something, a smaller share lacks only beer for the sailor than for the buyer.
3. Not worse off, on average over the seeds: the sailor has at least 90% of the buyer's merchants from year 6 to 8.
4. 40 and 60 merchants for the sailor are reported and are no gate.

| Normal | Before: first script, seeds 0 to 4, 12 years | After: repaired script, seeds 0 to 9, 15 years |
|---|---|---|
| Renaissance, sailor and buyer | every seed | every seed, minute 20 to 24 |
| Buyer has 40 merchants | 5 of 5 | 10 of 10, minute 20 to 28, seed 5 in minute 46 |
| Buyer has 60 merchants | 0 of 5 | 9 of 10, not seed 8 |
| Sailor has 40 merchants | 4 of 5, not seed 0 | 9 of 10, not seed 8 |
| Sailor has 60 merchants | 4 of 5, not seed 0 | 7 of 10, not seeds 0, 5 and 8 |
| Merchants from year 6 to 8, sailor and buyer | 21.9 and 22.0 | 23.2 and 24.3 (96%) |
| Houses held back by beer alone, sailor and buyer | 0 to 66% and 42 to 78%, the sailor worse on seed 3 | 0 to 10% and 34 to 77% |

The tests hold gates 1 to 3 on Normal, seeds 0 to 4. The wide runs are a report, and on the other difficulties they do not all hold (repaired script, seeds 0 to 9, 15 years):

| | Easy | Normal | Hard |
|---|---|---|---|
| Renaissance, sailor and buyer | 10 of 10 each | 10 of 10 each | 10 of 10 each |
| Buyer has 40 merchants | 10 of 10 | 10 of 10 | **9 of 10, not seed 8** |
| Beer alone holds the sailor back less | 9 of 10, on seed 9 it is 0% for both | 10 of 10 | 10 of 10 |
| Has 40 merchants, then 60: sailor (no gate) | 9 and 6 of 10 | 9 and 7 of 10 | 8 and 7 of 10 |
| Merchants from year 6 to 8, sailor and buyer | 20.1 and 24.4 (**82%**) | 23.2 and 24.3 (96%) | 20.2 and 15.2 (132%) |

- On Easy the sailor's town lacks tools, because the wood for charcoal runs out. With charcoal always in store and nothing else changed, the two are level (27.4 and 27.1).
- On Hard, seed 8, the buyer had 35 merchants at most. Beer held it back until year 8 at 7 a season, and tools as well from year 9. With charcoal always in store it had 40 merchants in minute 35. That is one game, and single games vary a lot, so it does not prove that 7 a season is enough on Hard.
- The averages are rough too: from seed to seed the two players differ by up to 15 merchants either way.

So sailing solves the beer, and then the town waits for tools and bread. In a town that always has food, planks, bread, tools and cloth in store, beer is the only limit. There the average from year 6 to 8 is (Normal, seeds 0 to 4):

| How the town gets its beer | Merchants |
|---|---|
| The full import, no ship | 98 |
| Ship and two hop gardens, nothing bought after the route starts | 58 |
| Both | 145 |

So a ship adds about 47 merchants to a player who buys everything the market has, and that is the sailor of the gates. A ship alone does not replace the full import. What it replaces is the buying itself: 24 beer by hand, every season.

**Taps.** The scripted buyer needs about one tap a minute on "Buy 5" before the Renaissance and two to three in it, with short stretches of up to nine, and five to six from the Industrial age on (seeds 0 to 4). That is a chore. The proposal is a standing order for the import, as a change of its own; this change does not add it.

### D7. "Bring hops home" is one command

`bringHome(port:good:)` runs at a tick boundary like every command, so a replay and a save give the same route. It finds the home port, the sea path and the free ship itself. The UI asks a pure query, `World.homeOffer(from:)`, for the goods and for what stands in the way, so the button and the command cannot disagree: both use the same function.

**Sea path.** A* over water tiles with integer costs, then the path is pulled straight: a stop stays only where the straight line would cross land by the validator's own sampling. With the colony's port on the side that faces home it took 0.1 to 0.2 ms and needed no stop in between; with the port near the colony's town center it took up to 1 ms and up to 10 stops (scripted route, 5 seeds each). The route runs there and back over the same stops, because `validate(route:)` does not check the line from the last stop to the first, and a ship would cut across land.

**One ship, several goods.** A ship can already carry more than one good; a route's list at a port may hold several loads. So a second good from the same port joins the same route and shares the hold, and only a port on a third island ever needs another ship. One thing in today's ships would break this: a load that finds nothing makes the ship wait up to 3,000 ticks, five minutes, before it tries the next. On a home route the ship tries everything and leaves as soon as something moved. Ordinary routes keep the wait, because players may rely on it.

**Stopping.** The port's callout and the ship's row show what runs, and one Stop button. Stop asks nothing, because one tap starts the route again. The ship keeps its cargo and lands it on its next trip home.

**What stands in the way is not an error.** It is said in plain text, with the next step as the button: a place for a port at home, or a place for a shipyard.

**Options on the canvas:** A, from the other island's port (2 taps, recommended); B, from the brewery that waits (2 taps; needs a brewery first, sends the same command, can follow later); C, from a map of the islands (4 taps, a new screen). With A the player stands where the hops lie, and the button names them.

**What stays of the detailed editor:** all of it, behind "Plan a route yourself". A home route carries a mark in the save. Once a player edits it there, the mark goes, and it is an ordinary route that no one-tap order touches.

**Where "Show me" lands.** On a free port site near the island's town center, not on the island's middle, or a player on a phone sees grass and no shore.

### D8. The house asks, once

A house of citizens asks once the player has three (D11 says why it no longer waits until the luxury is all it lacks). The simulation decides when to ask and reports it as an event, so the interface needs no rule of its own. `World.luxuryWish` is a pure query. Which island's house asked is stored in the save, or a reload would ask again. The thanks to the ship and the idle ship's banner work the same way: an event, and what it needs in the save of an island game. "Not now", the close button and 20 seconds of silence are the same answer. The wish then stays as the first row of "Ships & islands", with the same button. There is no badge, and the question never comes back.

The sailing steps replace the First steps card in the same place and reuse its view, so there is never a second card. They follow the world, like First steps, so a player who builds in another order is never told to undo it.

### D9. "Ships & islands"

It takes the place of the Routes sheet: islands, then ships with their routes, then "Plan a route yourself". On an iPhone in portrait the island's name in the top row opens it. The approved phone HUD says that the top row holds no controls, so this was a decision of its own on the canvas. It is approved. If the owner overrules it, the list opens from More, one tap further away; nothing else changes.

### D10. The default comes last

Making Islands the default is a two-line PR after everything else. It waits for the gate in "Performance".

### D11. The first citizens ask, and keep a beer

In the first playtest a newcomer had citizens from minute 5 and 12 to 18 of them for most of the hour, and no house ever asked for beer. A house asked only when the luxury was the one thing it lacked for merchants, so bread, tools and cloth had to be in store first. The town never had any of them.

**Decision.** Three rules, for the player's houses in an island game:

1. **Ask.** Once the player has three inhabited houses of citizens or higher, on any island, a house of citizens on an island where the crop does not grow asks for the luxury, whatever else it lacks. It does not ask once a ship brings the luxury or its raw good home. The question comes once per game, as before, and the wish stays when houses are lost.
2. **Keep.** A house of citizens takes one unit from its hub and keeps it. It does not use it up. The hub gives citizens nothing while it serves a merchants' house, or a house of citizens that lacks nothing else to move up. So beer goes to merchants first, as today. "First" is strict: while the hub serves any merchants' house, citizens get none, even when that house is full.
   A hub holds back a reserve of each good its houses need, and other markets can fetch only what is above it. A house that already keeps its unit does not count towards that reserve, so spare beer moves on to a market whose houses have none. A house that loses its unit counts again at once.
3. **Pay.** While it keeps the unit, the house pays $2 more tax per collection: a full house pays $14, not $12. The unit counts as the luxury the house needs to become merchants, so nothing is lost by drinking early.

**What the player sees.** The question, the wish and the sailing steps start with the third house of citizens. The question's "Show me Kelpwall" leads on to the port in the build tray (D15). The first unit that reaches a house brings the thanks at once, with what it is worth. From the question on, the house's card says "Beer would bring $2 more tax", then "Has beer: $2 more tax". Before it, the card stays silent, or it would advise the early purchase that made Hard towns stall. It also stays silent while the house's hub serves a merchants' house, because beer would not reach the citizens there.

**What else follows the wish.** The market's heading, the delivery, the port's callout and "Bring hops home" already read the wish, so they start with it and need no rule of their own. The merchants' use of beer does not change.

**What it costs.** No beer is used beyond today's: the unit a house keeps is the one it would have needed to move up. A $32 import pays for itself after 16 collections, 80 seconds or about one and a third seasons.

**Not chosen**

| Idea | Why not |
|---|---|
| Citizens drink regularly, like merchants | They would take the merchants' beer, and hops for them would become a duty |
| More residents in a house with beer | They eat, so a town short of food would get worse for being thanked |
| A one-off gift of money or a festival | Rewards the first unit only; the second house has no reason to want one |
| Keep the unit, with no effect until the house moves up | This is today's gap: the first load leads to nothing |
| $1 more for each resident ($12 to $18) | Measured, see below: the town gets rich far too early |
| Every house of citizens takes a unit as soon as merchants have one each | Measured together with the row above: 2 of 10 towns never had 40 merchants |

**Why three houses.** The first version let the very first house ask. The scripted player then bought up to six units of beer while no citizens' house was left to drink them, and more Hard towns stalled. Six houses cured that, but the newcomer of run A never had more than three lived-in houses in the hour, so nobody would have asked them. In their save they had 18 citizens, three full houses, in some seasons from 1204 on, so with three houses the question comes at about minute 16 or later in such a game.

**Measured.** The scripted player, seeds 0 to 9, buys as soon as a house asks. Two numbers in a cell: a town that only buys its beer / a town that also sails. D11, D12 and D14 are in all but the first column. The last column was played on the combined 0.3 branch (da22ffbc) with the final rule for the hubs' reserve.

| | Before | First house | Six houses | Three houses |
|---|---|---|---|---|
| Hard: towns that stall for more than 3 minutes | 2 / 2 | 5 / 6 | 2 / 2 | 2 / 2 |
| Hard: 40 merchants by minute 40, of 10 | 6 / 6 | 6 / 5 | 7 / 8 | 7 / 7 |
| Hard: a house asks, median minute | 21 / - | 1 / 1 | 12 / 12 | 6 / 6 |
| Hard: median minute of 40 merchants | 34.1 / 36.2 | 37.3 / 39.5 | 35.6 / 36.2 | 33.2 / 36.0 |
| Hard: towns that never have 40 merchants, of 10 | 2 / 0 | 1 / 0 | 2 / 1 | 2 / 1 |
| Normal: 40 merchants by minute 40, of 10 | 10 / 10 | 9 / 10 | 9 / 10 | 8 / 10 |
| Normal: median minute of 40 merchants | 29.2 / 29.4 | 29.2 / 29.8 | 28.2 / 28.4 | 27.1 / 31.0 |
| Normal: mean money at minute 15 | $5,158 / $4,687 | $5,995 / $3,635 | $6,637 / $5,146 | $6,780 / $4,168 |
| Easy: 40 merchants by minute 40, of 10 | 10 / 8 | not played | not played | 8 / 9 |
| Bankruptcies | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |

**Towns that get stuck.** Most of the towns that never reach 40 merchants only buy their beer, before and after this change. The market sells 3 a season, houses rise with their first beer, find no more and fall back. The limit stays: it is the reason to sail. That the game says nothing when it happens is #715.

**Two late towns on Normal.** Two towns that only buy, seeds 0 and 8, had 40 merchants at minutes 45.6 and 56.2, and before at 37.2 and 29.2. D11 and D14 together are the cause: the same branch without them gives the old minutes on all 20 seeds and difficulties compared. The citizens' first units are not. They take them before there are merchants, and from about minute 20 on the merchants drink nearly all the town buys. What decides is a threshold: the Renaissance raises the import from 3 to 10 a season, 40 merchants open the next age with 24, and a town that just misses them goes round at 16 to 31.

To see whether such misses became more frequent, towns that only buy were played on 30 seeds, on the same branch with and without D11 and D14:

| 40 merchants by minute 40 | Without | With |
|---|---|---|
| Normal, seeds 0 to 9 | 10 of 10 | 8 of 10 |
| Normal, seeds 10 to 29 | 19 of 20 | 19 of 20 |
| Easy, seeds 0 to 9 | 10 of 10 | 8 of 10 |
| Easy, seeds 10 to 29 | 19 of 20 | 19 of 20 |
| Median minute, Normal / Easy | 28.2 / 22.2 | 27.0 / 22.0 |

The new seeds show no difference. Over all 60 pairs five towns are late only with the change and one only without it. That can be chance, or a small drawback.

**Result: 8 of 10 buying towns on Normal, gate missed, accepted** (decided on 2026-12-25). The new seeds show no difference, all ten sailing towns on Normal make it, nobody goes bankrupt, and the same trap exists without the change.

**Gate before the core PR merges.** The same seeds on the final rule, buying and sailing, on Normal, Hard and Easy: no more stalled Hard towns than before, 40 merchants by minute 40 on Normal, mean money at minute 15 at or below $8,000 on Normal, and no bankruptcies.

**The way to the first load** no longer waits for a library either: see D14.

Island games already started ask at their next tick if they have three houses of citizens and never asked. Other games stay as they are. The save gets no new field.

### D12. A neighbour orders only what a ship can bring

A neighbour's order can only be delivered by ship, at its port. The game never checked for either. In the first playtest it offered two orders to a player without a port. The card said "by ship" only once they were accepted, and both failed, which cost favour with that neighbour.

**Decision.** A neighbour asks only when the player has a working port and a ship, and it has a working port of its own. Its offer then says "By ship to <town>." on the card and "By ship." in the banner, before the player accepts.

**Why not offer it with the next step?** An offer lasts one season, a minute at 1×, and the order about three. A player without a port cannot make that, so every such offer is a trap or a miss. The tester did build a port because of these orders, but with D11 the pull to sail comes from their own people, and earlier. The orders then come as a second reason to sail, once a player can fill them.

The crown's orders go by road and stay as they are. The rule holds in every game with rivals, old saves too. An order that is already on the board stays there.

### D13. Ports by name in the route planner

A route's stops are set by tapping the map. A rival's port is one small building on another island, and nothing says where. The tester started a route, could not find the port and gave up.

**Decision.** The planner gets one button, "Ports", with a menu of every port by name: the player's own by island, the rivals' by town. Picking one adds the stop, brings the map there, and adds the water stops around land, which `World.seaPath` already finds for home routes. Tapping the map works as before.

**Not chosen.** "Show me" on the accepted order moves the map to the port, but it helps only with orders, and the player still has to find the way back and set stops around the land. A second screen to build a route from lists is more than this needs.

### D14. The first load needs no library

Run A's tester opened the research at minute 18, built a library at minute 39 and spent the first 720 knowledge on Milling. Cultivation never came up. With D11 alone they would have heard "we want beer" at minute 5 and could not have grown any hops within the hour.

**What the first load needs, from the wish to a beer in a house**

| Step | What it needs | Locked by |
|---|---|---|
| Port on the colony, port at home | $250, 8 wood, 6 planks each | Seafaring, known since D4 |
| Two gardens on the colony | $60, 2 wood each | **Cultivation** |
| Brewery at home | $120, 3 wood, 3 planks; 2 hops make 1 beer | **Cultivation** |
| Wood and planks | Lumberjack and sawmill; the colony starts with 40 and 20 | nothing |
| Ship and route | The ship at anchor and "Bring hops home" | nothing |
| The beer to the house | The town center's porters or the house itself (D11) | nothing |

So Cultivation is the only thing missing. The other three cultures have the same chain with the same costs, and Cultivation unlocks theirs too.

**Decision.** A new island game starts with every technology that its culture's first load needs: today Seafaring and Cultivation. The start reads them from the port, the garden and the workshop, so a change to the technology tree cannot lock the first load again.

**Who is not touched.** Saved games keep the research they have, because only a new game sets it. "One island", an archipelago without the island game, and the campaign start as before. Rivals do not research, and their buildings never check the lock, so they need nothing for symmetry.

**What it costs in tension.** A player no longer chooses between beer and tools for the first research. Money takes its place: both ports, two gardens and the brewery cost about $775 to $900 with their roads, and the ports and the brewery $3 per collection. The scripted player had $141 at minute 5 and $632 at minute 10, so early beer means fewer houses for a few minutes. The import stays the quick and dear answer.

**What research still leads to.** Beer alone lifts nobody. Merchants also need tools (Mining and Metallurgy) and cloth (Weaving), 2,880 knowledge together, and bread, which Milling makes in quantity. So the library is still the way to merchants, to the Renaissance and beyond. Cultivation's 900 come off the way there.

**Expected effect, estimated.** The first load can land when the money is there: for the script around minute 8 to 11 instead of 14 to 16, for a newcomer some minutes after the question instead of after the library. Weaving comes about two minutes earlier for the script, so the first merchants may too. The risk is a town that spends its first money on ports and stalls. The sweep measures D11 and D14 together, and D11 alone if a gate fails. If only D14 breaks a gate, D11 stays and the question names the market instead.

**Not chosen**
- *A cheaper Cultivation*: it still needs a library first, and that was the wall.
- *Cultivation as a gift when the house asks*: a technology that appears by itself needs a banner to explain it.
- *A line "Research Cultivation first." in the steps*: not needed in new games. In older saves the locked tile in the build tray names Cultivation already.

### D15. "Show me" opens the build tray

The question's banner has a button today, "Show me Kelpwall". It moves the map to a free port site and puts up the "Set sail" card. There it stops: the player has to know that a port is in the build tray, and under which group. The card's steps can be tapped, but they only move the map as well.

**Decision.** No new button. "Show me Kelpwall", in the banner and in "Ships & islands", puts the card up and does what a tap on the first open step on Kelpwall does. When both of Kelpwall's first steps are met, that is the last one, and the port's card says what is still missing at home. A tap on an open step moves the map and opens the build tray at the building that is missing:

| Step | The map goes to | Then |
|---|---|---|
| Port on the colony | A free port site there | The tray opens at the port |
| Two gardens | The colony's port | The tray opens at the garden |
| Port and brewery at home | A free port site at home, or the home port | The tray opens at the port, or at the brewery once the port stands |
| Bring hops home | The colony's port | The port is selected, and its card has "Bring hops home" |

Where everything a step needs is being built already, a tap only moves the map.

The port's own "Show me" opens the tray in this way already, so this reuses it. No look changes.

**The tray leaves the place free.** On a phone of 375 by 667 points the open tray begins 170 points from the bottom, or ends 168 points from the left edge when the phone lies on its side. A port's whole plot at the map's centre stays clear of both up to a zoom of 1.7. A map that is closer than 1.5 goes back to 1.5 first; the usual zoom is 1.

**Buying a beer is not the button.** The market opens on the wished good already. A third button in the banner would offer the dear answer beside the one that leads to sea, and an iPhone's banner has no room for it.

## What was measured, and what is only an estimate

A throwaway scripted player in CityCore on Linux, never committed: Normal, a careful build order, one bot turn every 5 seconds of game time. The minutes are game minutes at 1×.

| What | Result | Seeds |
|---|---|---|
| Road tiles to a home port, today / coastal start | 23 to 43 / 0 to 9 | 20 |
| Distance to the colony by sea, coastal start | about 40 to 63 tiles | 20 |
| Sea path, colony port facing home / near its town center | 0.1 to 0.2 ms, no stop / 0.1 to 1 ms, 0 to 10 stops | 5 / 5 |
| Both ports, two gardens, ship and route: cost | $655 to $775 | 5 |
| From the first port to the first hops at home | 0.6 to 0.8 minutes | 5 |
| First hops at home | minute 14.4 to 16.1 | 5 |
| First merchant: today inland / today's rules on the coast | minute 15.5 to 17.5 / 15.6 to 18.2 | 6 / 5 |
| First merchant with this change: never sailing / sailing | minute 15.6 to 17.7 / 15.4 to 19.6 | 5 / 5 |

The import table is in D6. Its runs last eight years, 32 minutes at 1×. All runs had the port fix in place, and the four tiles of the near mine site kept free.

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

**Where it stands (24 December 2026):**
- Fixed: the ground was drawn again whenever a tree fell or was planted. Since #499 it is kept, and the slow frames in 40 seconds at 1× went from 169 to 2 in the simulator. Readings from before #499, the ones in #497 among them, no longer describe the game.
- Fixed: an open minimap stalled a large archipelago town every few ticks (#542). Since #545 a moving ship no longer redraws the map, and the frames over 100 ms in 40 seconds at 1× went from 133 to 0 in the simulator with four ships sailing.
- Open: the readings on the owner's iPhone, which come with a release.

## Risks / Trade-offs

- **[A newcomer never gets to a ready citizen house]** Merchants also need bread, tools and cloth. → The question must not be the only way: the idle ship speaks up at the end of year 3, and wood and planks give the ship a first load, though the town does not need them (D4). That was not enough: in the first playtest no house ever asked, so now the first house of citizens asks (D11).
- **[The mine site is built over]** The near mine site is a small rock that a player can build around or cover before Mining is known, and then there are no tools and no merchants. The scripted player did this on every seed until told not to. This is a risk today as well. → Not fixed here; it needs its own issue. The playtest notes it.
- **[Rivals and sailing together are much for a first game]** Two rivals on Normal is today's default for the archipelago. → Keep it; they start on other islands and never attack. The playtest asks what the tester thought of them.
- **[The import stops the wish]** A player who buys enough never sails. → At 3 a season it feeds about one house (D6), and the wish stays in the list. After the Renaissance the import can replace a route (D6).
- **[A sailor waits longer for steam power]** On 2 of 5 seeds the scripted sailor of the first runs never had 40 merchants at once, although the one who only bought did. → Section 8 found the cause: the script ran out of tools and bread, not beer (D6, "What the scripted sailor showed"). No rule changes.
- **[Tools and bread hold a town back after beer]** 40 merchants need three toolsmiths and five bakeries with everything behind them, for a player as for the script. → Not changed here; #598 has the numbers.
- **[Gathering empties the colony's town center]** The port takes the wood that the colony would build with. → It gathers only what a route loads, up to 40 a good at a time, and only after the player asked for that good. Watch for it in the playtest.
- **[Three iPhone changes meet in the same views]** → The UI PRs start after `phone-thumb-bar` PR 3 and PR 4b are merged.

## Migration Plan

Additive. Three optional keys in the save, no version bump. A build from before this change that opens an island game plays it as a normal archipelago. To roll back, New Game stops asking for island games; games already started keep their flag and their rules.

## Open Questions

- The owner may still overrule the approval with a comment on the canvas.
- Whether the frame rate allows the default (D10): the owner's iPhone readings are still to come.
