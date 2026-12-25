# Returning player: my towns grew new toys and nobody told me how they work (2026-12-25)

> Run D of [the round "a reason to sail"](2026-12-25-reason-to-sail-brief.md). The first part is the tester's own report; only the links to screenshots were cut down. The second part was added afterwards by the one who ran the round.

## Setup

- **Device:** iPhone simulator, portrait, 440 × 956 points. The game was already running when I got it.
- **Build, launch flags, save version, mode, difficulty, seed:** not recorded. The build was handed to me and the game showed none of these.
- **Town 1, Cairnsedge (island Marrow):** 13:45:41 to 14:16:29 by the clock, about 31 minutes. Autumn 1207 to Autumn 1214.
- **Town 2, Walnutby (island Ashford):** 14:17:50 to 14:48:21, about 30.5 minutes. Spring 1210 to Autumn 1216.
- **Ending:** both times I saved ("Saved"), quit to title and stopped at the half hour. The game never closed by itself.

Neither town greeted me with anything about what had changed since last time.

## Timeline

### Cairnsedge

| Clock | Game date | What happened | Screenshot |
| --- | --- | --- | --- |
| 13:45 | Autumn 1207 | $9,158, 32 people, "First steps 4/5" | |
| 13:47 | Spring 1208 | Found "Orders" in the ••• menu | |
| 13:50 | Winter 1208 | Accepted 30 planks for the Crown; it lapsed | [screenshot](2026-12-25-returning/01-order-lost-in-silence.jpg) |
| 13:56 | Spring 1210 | Filled 30 food for the Crown | |
| 13:57 | Summer 1210 | "Fire!" Four buildings burnt down | |
| 13:59 | Winter 1210 | Demolish cut my road | |
| 14:05 | Spring 1212 | Second sawmill at last | |
| 14:07 | Autumn 1212 | Built a port | |
| 14:12 | Winter 1213 | Second timber order lapsed | |

### Walnutby

| Clock | Game date | What happened | Screenshot |
| --- | --- | --- | --- |
| 14:17 | Spring 1210 | $15,433, 26 people, five islands, "Fire risk · Summer" | |
| 14:19 | Summer 1210 | A house burnt before my fire watch was up | |
| 14:22 | Spring 1211 | Found a rival, five idle ships and three bare islands | [screenshot](2026-12-25-returning/04-five-idle-ships.jpg) |
| 14:28 | Summer 1212 | Found where ship cargo is set | [screenshot](2026-12-25-returning/06-where-cargo-is-set.jpg) |
| 14:30 | Autumn 1212 | First cargo: 20 planks | |
| 14:39 | Autumn 1214 | Sent 72 planks to the Crown for $720 | [screenshot](2026-12-25-returning/08-the-720-order.jpg) |
| 14:41 | Spring 1215 | Spent stored knowledge on everything I could | |
| 14:48 | Autumn 1216 | $28,775, 26 people. Saved | |

## What was fun

- **My own ship sailing a white line between my port and the rival's**. I wanted to watch it all day.
- **The $720 order.** I had the planks, pressed Send, and porters carried them off ([screenshot](2026-12-25-returning/08-the-720-order.jpg)).
- **A rival with a face.** Bay of Knives has tall red-roofed blocks and is ahead of me. I want to catch them.
- **Seasons.** Snow with lit windows, autumn woods, summer evenings.
- **Hints that told me what to do:** "build a forester beside it", "21 open grass in reach", and the fire watch's "Covers 7 buildings within 8 tiles by road".

## Confusing or frustrating

1. **Planks vanish (Cairnsedge).** I bought 10 and the Orders board still said "In stores 0 of 20". My houses turned to red-roofed stone and back to timber again and again, and people left. A house's "Actions" offered only "Demolish", so I could not hold it back. [screenshot](2026-12-25-returning/02-no-planks-for-the-fire-watch.jpg).
2. **Accepted orders fail quietly.** I saw no message for any of the three I lost. I found "Crown −2" and "Bay of Knives −2" on the Orders board. An offer I ignored did get a card: "An offer from Bay of Knives lapsed — Ignoring an offer costs nothing." [screenshot](2026-12-25-returning/01-order-lost-in-silence.jpg).
3. **I accepted the wrong order.** I reached for the Crown's $312 job as spring ended. The next screen showed Bay of Knives' $80 job accepted instead. I think the Crown's card ran out and theirs slid under my finger.
4. **Ship cargo is hidden.** The screen said only "Tap ports and water to add stops." I made a route, put a ship on it, and it sailed "Empty". Cargo is set by tapping the little stop label in the route bar. That took me about five minutes to find ([screenshot](2026-12-25-returning/06-where-cargo-is-set.jpg)).
5. **Adding my port as a stop was fiddly.** One tap gave "Ships can't stop on land.", the next added "1. Sea", and only the third added "1. Your port (186, 175)". I do not know what those numbers are.
6. **"Unload at their port"** is what the neighbour's order asks, but their port offers only "Buy" and "Sell". My food run never delivered in time, so I cannot say whether "Sell" counts.
7. **Greyed buttons with no reason.** "Route from here" on my port was grey in both towns ([screenshot](2026-12-25-returning/03-harbour-without-a-reason.jpg)). The port in Cairnsedge also showed an empty grey bar for minutes.
8. **Knowledge is invisible.** I never saw how much I had. Research happens on one tap. In Walnutby five researches went through one after another.
9. **Fire comes faster than the answer to it.** Cairnsedge warned me about a minute ahead, and I had no planks for a fire watch. In Walnutby the watch also needed a road before it did anything.
10. **A full Stocks list says nothing about limits.** A lumberjack said "Output stuck: no room for wood" while Stocks showed only "39".

## Bugs

These are things that looked wrong to me. I did not repeat any of them from a fresh launch, so treat the steps as "what I did".

1. **Demolish takes a road tile without asking** (Cairnsedge, high).
   - Expected: a question, or an Undo as roads get.
   - Happened: with Demolish chosen I tapped near a ruin. Every house then said "Its road doesn't reach the town center". I saw no question and no Undo. Re-laying one road tile fixed it.
2. **A green tick while the price shows short** (Cairnsedge, low).
   - Expected: a grey tick while the port showed "0 of 6" planks in red.
   - Happened: the tick was green and the port was built. Planks may have arrived in that moment.
3. **A ship keeps buying and carries the load back** (Walnutby, medium).
   - Steps: route with "Buy 20 Planks" at the rival and "Unload 20 Planks" at home, one ship.
   - Happened: the ship's load grew to "61 planks", then "100 planks". The rival's stock fell from about 90 to 11. My guess is my stores were full.
   - [screenshot](2026-12-25-returning/07-ship-with-61-planks.jpg).
4. **The bin deletes a route at once** (Walnutby, low). There is no question and I saw no undo.
5. **A house card with "Demolish" while the top bar says "Bay of Knives (rival)"** (Walnutby, unsure). It came up as I pressed Commit. I did not try Demolish and could not tell whose house it was. [screenshot](2026-12-25-returning/05-demolish-on-the-rivals-island.jpg).

## Balance

- **Money stopped mattering.** Cairnsedge went from $9,158 to $24,286, Walnutby from $15,433 to $28,775. Cairnsedge's "First steps" panel showed tax $56 against upkeep $3.
- **Planks decide everything.** The market sells 10 a season at $12. The rival sells them at $10.
- **Order pay is uneven.** 72 planks paid $720. 50 food for the neighbour pays $80.
- **The rival outgrew me:** from 17 people and $24,808 to 46 and $40,464. I went from 26 and $17,276 to 30 and $25,557.
- **Food ran out** while my own food ship was loading: Statistics showed "-37".

## Top 3 changes

1. "Let me keep planks back, or at least tell me who took them."
2. "Tell me when something goes wrong: an order lost, houses losing their stone, why a button is grey."
3. "When I make a route, ask me what the ship should carry."

## Fun rating

**6/10.** I would keep playing Walnutby: the rival, the ships and the Crown give me reasons. I would leave Cairnsedge alone until planks stop disappearing. Both towns are lovely to look at. What wore me down was guessing at rules the game could have told me.

## For the team: checks, saves and answers

| Check | Result |
|---|---|
| Old saves stay as they were | Pass. Nothing about sailing or beer was added to either town. |
| The game stays open | Pass for this run. |

Both saves are loaded again on the build that follows, for a short re-check.

`playtester-returning`, iPhone 17 Pro Max portrait, 0.2.21 (159feeaa). Saves made in 0.2.20: single island 13:45:41 to 14:16:29, islands 14:17:50 to 14:48:21. The game never closed by itself; the restart at 14:17:11 was the operator's, to change the save. Before the run each save was loaded four times in 0.2.21 and stayed open.

| In the save | Single island, before | after | Islands, before | after |
|---|---|---|---|---|
| Ships | 0 | 0 | 5, idle | 6 |
| Routes | 0 | 0 | 0 | 2, both made by the player |
| Island-game state (wish, second island) | none | none | none | none |
| Regular delivery, beer to buy | none | none | none | none |
| Beer in the market | sell only | sell only | sell only | sell only |

The sixth ship came from the shipyard the save already had, not from the new version. In spring 1216 production used 43 wood and 10 planks, against 20 to 24 wood and no planks in the seasons around it. A ship takes 20 wood and 10 planks. No planks were in store that season; the next one, 8 of 26 residents were peasants again. The player did not notice the ship.

### The harbour that never finished

In the single-island save after the run: port `waiting_for_materials`, wood 8 of 8, planks 0 of 6.

### Answers, word for word

1. I picked up two old towns and kept them alive: I bought and sold at the market, fought off fires, cleared ruins, built sawmills, a port, a fire watch and a forester, and took orders for the Crown and my neighbour. In Walnutby I also set up my first ship routes and finally sent the Crown 72 planks for $720.
2. Yes, two of them, though only in Walnutby. One fetched planks from Bay of Knives to my island, and the other was meant to carry them 50 food, but that order lapsed and the ship left my town short, so I paused it.
3. Planks had ruled me in Cairnsedge, and the market only sold me 10 a season. When I saw the rival had about 90 at $10, and I had five ships doing nothing, I wanted to stop begging for planks.
4. I'd have kept buying 10 at a time and watching my houses swallow them. I don't think I could have filled that 72-plank order without the ship, because most of what I sent had piled up after it started sailing.
5. The planks: in Cairnsedge my houses grabbed them the moment I bought them, so I was forever buying and racing to build before they were gone. The fire also dragged me away from looking round Walnutby, but I didn't mind that as much, because I could see why.
6. I'd fix that plank ship so it stops hauling a hold full back and forth, then go after bread, tools, cloth and beer to get merchants. Twenty merchants should open the next age, and Bay of Knives is already there.
7. The house cards said that to become merchants my people need bread, tools, cloth and beer, and the last banners about people actually leaving were short of food and short of planks. I made none of those four at home because I'd only just unlocked most of the research for them and hadn't built any of it.
8. I don't have any beer, and never did. I tried nothing beyond unlocking Cultivation, which offers a hop garden and a brewery; I only saw that the market would take beer at $8.
9. Nothing called a regular delivery ever came up in my game. All I had was the ship on a route I drew myself, so I can't choose between them.
10. Yes, in Cairnsedge: from about 14:01 to 14:04 I could only wait for a plank and poke the tick, and in the last few minutes, after about 14:12, I was mostly watching the clock and reading screens. In Walnutby only the last couple of minutes felt like that.
11. (Extra: how many ships at the start and the end of Walnutby?) Five at the start and five at the end. It struck me that all five were lying at anchor when I arrived and nothing had suggested using them; I only ever put two to work, and both were paused when I left.
