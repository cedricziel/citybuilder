# What would make this game great, and the next six releases

Written 2026-12-23 against `main` at 5e8acce2, just before 0.2.14 (#452). A proposal for the owner, not a spec. It sits beside [`game-direction-pile.md`](game-direction-pile.md) because `openspec/explorations/` holds direction that comes before an OpenSpec change. Each piece still needs its own change, and a canvas where `CLAUDE.md` asks for one.

**In short.** The game has a working economy, a pretty town and a careful first hour. It lacks a reason to leave the first island. The default game is one island with no neighbours, and even in an archipelago every good can be made at home. Fix how building feels on a phone, make the sea matter, then add content on top.

## How to read the evidence

- **Time.** A game year is 2,400 ticks, which is 4 minutes at 1×. So 26 minutes is year 6.5, the median year in which the scripted Normal town reaches the Renaissance (archived change `decline-grace`). I infer that the audit's 26 minutes is this moment.
- **Bots** never hesitate. People are slower: one newcomer, on a slow simulator, was still on their first houses after 25 minutes (`playtests/2026-10-30-market-hub.md`).
- **Playtests** all ran in simulators, none on a real phone. None sailed a ship or reached merchants (#430).
- **Balance numbers are aging.** Every weekly sweep since 9 November was cancelled. #449 should merge before any balance work starts.

## Six pillars

| Pillar | The player feels | It works when | Today | Gap |
|---|---|---|---|---|
| **1. Chains that interlock** | "If I fix the charcoal, three things improve." | A tester names the cause of a shortage within a minute. Most made goods have two or more uses. | 15 goods per game, longest chain four steps. Wood and planks compete well. Flour, wool and cloth each have one use. | No new good after the Medieval age. Nothing warns that use has passed output (#295). |
| **2. A sea worth crossing** | "I need that island, and my neighbour wants it too." | Most players run a route in their first hour because they want something. | Ships, routes and rival ports exist. The default game is a single island. Rivals build seven kinds of building and own no ships. | No need for a second island, no act of settling one, and neighbours who never react. **The biggest gap.** |
| **3. People who change the town** | "My street grew up." | You can tell a rich district from a poor one in a screenshot, and layout decides which it becomes. | 60 house looks and visible porters are a real strength. Three tiers, separated only by goods. | No services, no fourth tier, no better building material. |
| **4. A long game with a point** | "One more year, then I finish it." | Testers can say what they want next at hours 1, 3 and 10. | Four scenarios, an empty campaign screen, 11 trade orders, one seasonal event a year at most. | Nothing new after the Renaissance. The next age needs 40 merchants, and bot towns average 27 in years 8 to 10 (#320). |
| **5. A place you like looking at** | "I just watched it for five minutes." | Testers take screenshots unasked. | Seasons, night glow, animals, carts, original music. The newcomer said it "made me smile". | Workshops all look alike, the harbour is empty, and you can't decorate. |
| **6. Effortless in the hand** | "I thought it, and it was there." | A row of houses goes down with one thumb and no misplaced tile. | Buttons are 44 pt now, refusals explain themselves, and phones start zoomed out. The owner still finds it clunky. | The building outline can't be dragged, pause opens a menu that blocks planning, and nothing can be undone. |

Pillar 6 comes first in time, because the player reaches every other pillar through it. Pillar 2 comes first in value.

## Where the game goes quiet

**The first 10 minutes.** The player starts in the Medieval age with $1,000, 6 wood, 5 planks and 2 food. They place a farm, a lumberjack, a sawmill, roads and three houses, then sell surplus. They want the red icon to go away. Their real decision is what to spend five planks on: a sawmill takes one, a house four. *It goes quiet* when the five First steps are done and the guide has nothing further to say. For a new player this comes long before minute 26.

**The first hour.** Minutes 10 to 26 are the best stretch: bread, ore, charcoal, iron, tools, cloth and a luxury all arrive to win merchants. The player decides what to research first and where the wood goes. The weak spot is waiting: one library alone needs 12 minutes for a 720-point tech. *It goes quiet* at the Renaissance, which brings one building, the gallery. From then until 40 merchants the player builds more of the same, with an order every three minutes or so and about one seasonal event every eight.

**Hour ten.** That is game year 150 at 1×. Nobody has played it: the longest playtest covers 26 game years and the main pacing sweep stops at year 10. From the data, a player past every merchant gate has a power plant and no further unlocks, chains or goals. *It has been quiet for hours.* They should be running four or five islands that feed one capital, holding off a neighbour and finishing one large project.

## Challenging the backlog

**Missing.** No open issue covers these:

1. **The default game.** #439 makes islands differ only in archipelago games, and #440 first improves the single island. Most new players would see neither reason to sail.
2. **Settling as an act.** Free islands already belong to the player, with a town center and starter goods. Claiming land should cost a ship and its cargo, and feel like an arrival.
3. **A route in a few taps.** "Bring beer home from here" should be one choice, not waypoints and a manifest editor.
4. **Dragging the building outline.** Today a drag pans the map instead.
5. **A great project for the late game** that needs goods from several islands. The monument takes only wood, planks and bread.
6. **Proof.** A session on a real phone every release, a frame-rate target for a large archipelago town on an older iPhone, and one playtest past the Renaissance.

**Merge.**

- #400 and #261 into #439, and #427 into #440.
- #402, #403, #404 and #258 into one "fourth tier" design. Apart, they would retune the same economy four times.
- #405, #263 and the visiting trader from #406 into "neighbours".
- #241 and #413 into one overlay, and #237 and #430 into the campaign.
- #388, #343, #426, #411 and #412 into one phone-building canvas.
- Replace the five topic epics with the releases below as milestones.

**Cut or postpone.**

- **Cut:** pirates and escorts (#406), the unused 3D package (#438), and any search for a solvency role for the market (#268). Its job becomes selling a small, dear supply of what you can't grow yet.
- **After these six:** cultures that play differently and charters (#429, #260), the Modern age's chain, rivers and elevation (#436), workshop upgrades (#262), transport per age (#236), loans (#408, no bankruptcies in 180 bot games), weather (#435), winter needs (#259), controllers and Pencil (#420), and Apple TV release work (#63, #76, #77).
- **Workforce (#401) waits, against epic #395's order.** It would keep poor houses useful, but it touches every producer in every save. Decide once the fourth tier has been played.

**Out of date.** #402 says merchants swing between 0 and 60. Later sweeps held 20 or more in 58% of late turns (#320), and a fix since then raised the average of the eight games probed (#336). What remains is the climb from 27 to 40.

## Six releases after 0.2.14

Coding is the fast part. Releases 2, 4 and 5 each need at least two rounds of sweep, play and retune, and art needs canvas approval first. Each release also moves the screens it touches to the parchment style and authored icons (#421, #422), and takes a share of the message log, settings and accessibility work (#418, #423, #424).

### 1. "Building feels good" (small)

- **Contents:** drag the outline with a finger; controls that stay on screen (#388); straight road drags with a price (the road half of #411) that never open a menu (#343); look around and build while paused (#412); captioned material chips and lock reasons (#426); visible roads in autumn and snow (#334).
- **Depends on:** one canvas for the phone HUD. Undo, move and copy (#410) wait.
- **Balance risk:** none expected.
- **Succeeded when:** the owner, on their own iPhone, builds a farm, a sawmill and three connected houses with no misplaced tile and stops calling it clunky. Record taps and time on 0.2.14 first.

### 2. "A reason to sail"

- **Contents:** #439's first slice, where the merchants' luxury grows only on another island; islands as the default new game, with a single island one tap away; routes in a few taps; ship selection and an island list (#417); First steps that continue as far as the first route (#416); undo (part of #410).
- **Depends on:** release 1, #449, and a scripted player that uses a second island. #439 leaves that to its third milestone, but without it no sweep can show that the colony pays off.
- **Balance risk:** high. Merchants could stall for players who don't sail. #439's costly luxury import is the safety net.
- **Succeeded when:** four of five fresh testers have a working route within an hour and can say why they built it.

### 3. "New shores"

- **Contents:** seeded islands and archipelagos (#440, both parts); settling an unclaimed island by ship; soil and ore that differ (#439's second milestone); one map overlay for soil and reach (#241, #413); rates and a shortage warning in the stocks tray (#415, #295).
- **Depends on:** release 2. The proposals plan seeded single islands before #439, but both say the first slices don't touch, so I would flip the order.
- **Balance risk:** medium. Some seeds could be unfair, so #440's validator and sweeps must pass. Old saves keep their islands.
- **Succeeded when:** testers start a second game unasked and call its island different.

### 4. "The town grows up"

- **Contents:** a fourth tier (#402); two services that reward layout, such as a chapel and a tavern (#258); brick for better houses (#404); one Renaissance chain of four or more steps (part of #403); a chain viewer (#414); a first set of decorations (#428); house variants (part of #434); move and copy (#410).
- **Depends on:** the overlay from release 3. Start its canvases during release 2: even from the Renaissance on, the tier needs 12 house looks.
- **Balance risk:** the highest. It moves every merchant number, including the 40-merchant gate. Tune the tier first, then add the chain.
- **Succeeded when:** new things keep arriving to minute 60 at 1×, and most scripted Normal towns reach the Industrial age.

### 5. "Neighbours with plans"

- **Contents:** rival ships and claims on free islands (part of #405); attitudes, treaties and embargoes (#263); a visiting trader (part of #406); a busy harbour with its sounds (parts of #437, #433).
- **Depends on:** settling from release 3, since rivals claim land by the same rule.
- **Balance risk:** medium to high. Rivals level off near 53 residents, so they may be too weak to matter, or claim land before a slow player can. Announce every threat and give it an answer. No war.
- **Succeeded when:** testers can name a neighbour and tell a story about something it did.

### 6. "The long game"

- **Contents:** the six-chapter Long Chronicle (#237), whose rules and screens are mostly built; a great project fed by several islands; one Industrial chain (rest of #403); more orders and scenarios (#430); music that follows the town (#432).
- **Depends on:** a settled economy. Chapters tuned earlier would be tuned twice.
- **Balance risk:** medium. Each chapter needs its own sweep.
- **Succeeded when:** at hour ten a tester can say what they are working towards, and half of those who finish chapter 1 start chapter 2.

## The one change

**Start every new game among islands, and make the town's best residents want something that grows only across the water.** This is the core of release 2.

It moves the most because the parts already exist. Ports, shipyards, routes, rival markets and luxury chains are built, yet a default game needs none of the sea. One rule turns them into a goal, a journey and a supply line that can fail. It also makes later content worth more. On one island a new good is one more building. Among islands, the player must also decide where to make it and how to ship it.

**The strongest case against it.** It adds no new goods, so the quiet may only move from minute 26 to minute 40, while a fourth tier would fill it directly. It puts sea routes on a phone, the least tested part of the game, in front of every new player just when the game is at its best. And some people only want one tidy island.

I still choose it. A fourth tier on one island makes a longer list, and the player would finish that too. The phone objection is right, so release 1 comes first and routes must take a few taps. Single island stays in the dialog, and the import lets a small merchant quarter live without a ship.

**What would change my mind:** if, after two rounds of tuning, fewer than three of five testers sail within an hour, make the single island the default again and bring release 4 forward.

## Not verified

- I ran no build, sweep or playtest. "Clunky" is the owner's word. The phone findings come from specs, code and simulator reports.
- Hour ten is worked out from the data. The tester thresholds are my judgement, not measured baselines.
- The audit is not in the repo. I know it only through the issues that cite it.
