## Context

An island game sells the culture's luxury at the market: 3 units a season before the Renaissance, 10 in it, 24 from the Industrial age on. This text says "beer"; the other cultures have wine, tea or coffee.

A house of merchants drinks one beer every 100 ticks, so 6 a season. Steam power needs 40 merchants at one moment. That is five full houses, which drink 30 a season. A town that only buys can touch 40 for a moment, but cannot hold them on 10. Most pass within a minute of entering the Renaissance, because many houses are ready to move up at once. A town that just misses it goes round at 16 to 31.

### What the player sees today

| Where | What it says | What is missing |
|---|---|---|
| Icon over the house, and its card, while it is still merchants | "Short of beer: residents will leave" | Why there is none. It goes away once the family has fallen back |
| Banner, once per session | The same words | The same |
| Market | "Sold out this season" | When more comes. That the town drinks more than is sold |
| Regular delivery | "None came: the market had no more" | The same |
| "Ships & islands" | "Your citizens want beer. Hops grow on Kelpwall" | Nothing links it to the family that just fell back |
| Research | "Requires: Printing Press, 40 merchants" | How many there are |

So every part is somewhere, and nothing puts them together. A player who only looks at the houses learns that beer is short, and buys more, which the market does not sell.

### What the games show

The scripted player only buys, 30 seeds on Normal, on the combined 0.3 branch (da22ffbc). The first family falls back between minutes 15 and 18, half of them by minute 16, in all 30 games. The market has nothing left that season in any of them. That is about 9 to 17 minutes before the Renaissance. A player who hears it then has time to act before the trap.

Ten towns that sail from the start lose no family before their ship has landed hops: it lands at minutes 6 to 7, and the first family falls back at minute 17 or later.

## Decisions

The words are those of option B on the canvas, approved on 2026-12-25. Each place says one thing:

| Place | Says |
|---|---|
| Banner | What happened, and what to do |
| House card | Why, and until when |
| Market | How much it sells, and how much the town drinks |
| Research | How far it is to the next age |

### D1. One banner, when the first family falls back

> **A family moved back down**
> There is no beer left. A ship can bring hops from Kelpwall.
> [Show me Kelpwall] ✕

> **Eine Familie ist abgestiegen**
> Es gibt kein Bier mehr. Ein Schiff kann Hopfen von Kelpwall holen.
> [Kelpwall zeigen] ✕

- **While the market still has some,** the first sentence is "Your stores have no beer." / "In deinen Lagern ist kein Bier.", because "There is no beer left" would be untrue. The ship sentence and its button stay.
- It shows once per game, for the player's houses in an island game, when a house of merchants falls back and the luxury was short past its grace.
- It stays silent once a ship sails a route that brings the luxury or its crop home, or has brought it. This is the condition of the first question.
- It uses the look, the place, the 20 seconds and the queue of the first question. "Show me" moves the camera to the port site and starts the "Set sail" steps, which also ask for the brewery at home. So the banner need not explain the way.
- **No island of the player's grows the crop:** the second sentence names the season after today's, for example "The market has more in spring." / "Im Frühling hat der Markt neues.", and the button is "Go to the market" / "Zum Markt". The market may still have some that nobody bought. Then the text is "Your stores have no beer. The market still has some." / "In deinen Lagern ist kein Bier. Der Markt hat noch welches."
- The words name no tier, because German would need a third case of every culture's word for merchants.

The simulation decides and reports it as an event, as with the question (`add-reason-to-sail` D8). That it was told is an optional value in the island game's part of the save, like `lastDelivery`: a plain value with a default would make older saves unreadable.

### D2. The house card gives the reason, and keeps it

The banner is gone after 20 seconds, and the warning on the house goes with the fall. Then the card shows a house of citizens and nothing about beer. So the reason stays on the card while the luxury is **the only thing** the house lacks:

- **A house of merchants** whose luxury is the only need it is short of: "Short of beer: residents will leave", as today, and then the reason.
- **A full house of citizens** that lacks only the luxury to move up: "Only beer is missing to move up." / "Zum Aufstieg fehlt nur Bier.", and then the reason. This replaces "Next: Merchants need ...".

The reason is one sentence about the market and one about the crop:

| Market | English | German |
|---|---|---|
| Nothing left | The market is sold out until spring. | Der Markt ist bis zum Frühling ausverkauft. |
| Some left | The market still has beer. | Der Markt hat noch Bier. |

| Crop | English | German | Button |
|---|---|---|---|
| Grows on an island of the player's | Hops grow on Kelpwall. | Hopfen wächst auf Kelpwall. | Show me Kelpwall |
| Waits there, and a ship has no route | 12 hops wait on Kelpwall, and your ship has no route. | Auf Kelpwall warten 12 Hopfen, und dein Schiff hat keine Route. | Show me Kelpwall |
| A ship brings it, but too little | What your ship brings is not enough. | Was dein Schiff bringt, reicht nicht. | Show me Kelpwall |
| Grows on no island of the player's | Hops grow on none of your islands. | Auf keiner deiner Inseln wächst Hopfen. | None |

- While the market still has some, only its sentence stands there, with "Go to the market". That is the quickest way.
- "Too little" needs a ship that has landed the crop, and none of the crop left at home. On the first trip, and while hops wait at home for the brewery, only the market's sentence stands there. The ship is not to blame then.
- **One rule for the season.** The card asks for the market's own quote and for the season after today's. The market starts afresh in the tick that changes the season, so card and market never disagree.
- **One line about beer.** A house of citizens shows either "Beer would bring $2 more tax" (#689) or this reason, never both. The reason wins, because moving up is worth more than the tax.
- **On a phone in landscape** the reason stands right under the title, and the needs scroll below it.

The card asks for this when it is read. The game does not look through the houses for it every tick.

### D3. The market says how much, Research says how far

**Market,** one line under the trade buttons of the luxury in an island game, while the player has merchants: "3 each season. Your merchants drink up to 6." / "3 je Jahreszeit. Deine Kaufleute trinken bis zu 6." It stands there before the beer runs out, too. The two numbers next to each other are the whole explanation, and they stay right in every age. It is "up to", because a house without beer drinks none. "Sold out this season" and the regular delivery's lines stay as they are: when more comes is on the card.

**Research:** "20 merchants (you have 8)" / "20 Kaufleute (du hast 8)". Only the technology that opens the next age counts. It is the place where a player looks who wonders why the next age does not come, and it helps in every game.

### D4. The rule stays

Two changes of the Renaissance step were played: an import of 15 instead of 10, and steam power at 30 merchants instead of 40. To compare, the same towns with today's rule and a player who does what the banner says: it only buys until a family falls back, and then starts to sail. "At the first" is when the banner would show. "In the Renaissance" is the first family that falls back there, the player who waved the banner away or starts late.

Minute of 40 merchants, Normal, the three towns in the trap:

| Seed | Only buys | Import 15 | Steam power at 30 | Sails from the first | Sails from the Renaissance |
|---|---|---|---|---|---|
| 0 | 45.6 | 32.3 | 33.0 | 33.1 | 36.3 |
| 8 | 56.2 | 32.2 | 31.7 | 29.5 | 34.2 |
| 27 | never | 33.3 | 31.1 | 29.9 | 34.5 |

All towns, Normal:

| | Today's rule | Import 15 | Steam power at 30 |
|---|---|---|---|
| 40 merchants by minute 40, of 30 | 27 | 30 | 30 |
| More than 5 minutes from the Renaissance to 40, of 30 | 4 | 0 | 0 |
| More than 10 minutes, of 30 | 3 | 0 | 0 |
| Median minute of 40 merchants | 27.0 | 27.0 | 27.0 |
| Bankruptcies | 0 | 0 | 0 |

Average merchants from year 6 to 8, Normal, seeds 0 to 9: 25.5 for the town that only buys, 25.9 with an import of 15, 36.0 for the town that sails from the start, 39.7 for the one that starts at the banner.

On Easy, towns 0 and 11 reach 40 at minutes 25.2 and 27.3 when they start to sail in the Renaissance, and at 42.2 and never when they only buy. The third late town on Easy, seed 3, runs out of wood and tools with beer in store. No message about beer helps it. The two rule changes were not played on Easy or Hard.

**Recommendation: words only, no rule change.**

- The way out exists and works. Every town that was stuck for beer got out within five minutes of starting to sail.
- Sailing gives about 40% more merchants from year 6 to 8, and a town that starts at the banner still gets that. Neither rule change moves this average much, so these runs do not show what a higher import costs the ship later. An earlier measurement hints at it: a delivery of 10 a season already did as well as a ship (`add-regular-delivery` D1).
- The rule changes free the town without telling the player anything. The families still rise and fall from minute 16 on.

| Not chosen | Why |
|---|---|
| Import 15 in the Renaissance | Works, and is the smaller of the two: one number, island games only. Kept in reserve, see Risks |
| Steam power at 30 merchants | Works, but the technology is the same in every game, so it would also come earlier in games without islands |
| Import 12 | Not played, to keep the number of games down |
| A second banner in the Renaissance | The market and Research say it all the time, and the first question comes only once, too |
| The banner alone (option A on the canvas) | It is gone after 20 seconds, and a player who opens the house later finds nothing |
| When more comes, in the market, too | The card says it. Each place says one thing |
| A warning before the beer runs out | Belongs to #295, for every good |

### D5. Determinism and layers

The event follows from the world's state in the tick and uses no random number, so two equal worlds stay equal. The rule, the reason and the number live in CityCore, which stays free of Apple frameworks. The words live in CityUI.

## Risks / Trade-offs

- **[The scripted player does what it is told at once, with a ship at hand and money for every building]** It had hops at home about a minute after the banner. A person needs longer. → The numbers show that the way out works, not that people take it. The next playtest shows that: does a player who saw the banner say why the family fell back, and do they sail?
- **[Players who read it stay stuck]** → Then raise the import in the Renaissance to 15, for island games only. It is one number in `packs/ages.yaml`. Before that, play it on Easy and Hard.
- **[Two banners about the same beer]** "Short of beer: residents will leave" can come up to three intervals before this one. → That is a warning and then what came of it. If it reads as noise in the playtest, the first one gives way.
- **[A ship that brings too little]** The banner stays silent then. → The house card says it, and the market says how much the merchants drink.
- **[Long German lines on a phone]** → The canvas shows them at 375 points. The UI PR checks iPhone, iPad and Mac.

## Open Questions

- None.
