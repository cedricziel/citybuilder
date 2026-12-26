# Brief for section 5: the question, the steps and the thanks

For whoever builds the views. The rules are in `specs/platform-shells/spec.md` ("A house asks for the luxury", "Sailing steps", "The first merchants after sailing", "A ship that waits too long"). If this brief and the spec disagree, the spec wins.

The simulation part is done. CityCore decides when each moment happens and remembers it in the save. The views show it and move the camera; they need no rule of their own.

**You need on your branch:** #537 (the events and the wish), the sailing steps query stacked on it, #518 (where "Show me" lands) and #524 (the route banner and `showHarbour`).

## What feeds what

| To show | Read | Notes |
|---|---|---|
| The question | event `.houseAskedForLuxury(house:)`, then `world.luxuryWish` | `chain` has the crop, the good, the garden and the workshop; `islandID` is the island to name |
| "Show me Kelpwall" | `session.showHarbour(on: wish.islandID, animated:)` | Goes to the player's port there, or to a free site for one. Then show the card |
| "Not now", 20 seconds of play | nothing | The question counts as asked from the tick of the event, so no command is needed |
| The card "Set sail" | `world.sailingSteps` | `met` has the steps the world meets now; `islandID` and `homeIslandID` are the islands to name |
| The thanks | event `.shipThankedForLuxury(house:from:)` | Name the island `from`. "Go to the house" centers on the house |
| The idle ship | event `.shipStillIdle(ship:)`, `world.colonyIslandID`, the island's stock from the snapshot | The event comes once, at the end of year 3 |

`SailingSteps.Step` has four cases, in the card's order:

| Case | Text | A tap goes to |
|---|---|---|
| `port` | step 1 | `showHarbour(on: islandID)` |
| `gardens` | step 2 | `showHarbour(on: islandID)` |
| `homePortAndWorkshop` | step 3 | `showHarbour(on: homeIslandID)` |
| `bringHome` | step 4 | `showHarbour(on: islandID)` |

## Boards

[Citybuilder: a reason to sail](https://claude.ai/artifact/3QRYCMAC36bYP4JNG254e4), approved with option A. It had no comments on 2026-12-24; read them again before you start, because a comment from the owner overrides the approval.

| Board | Shows |
|---|---|
| `p1-ask`, `l-ask`, `s-ask` | The question: portrait, landscape, small iPhone in German |
| `p1-steps` | The card after "Show me", 0 of 4 |
| `p1-order` | The card when the port and the brewery at home came first, 1 of 4. A met step loses its second line |
| `p1-beer` | The thanks |
| `p1-idle` | The idle ship: the look of `p1-beer` with one button. Approved without waiting for a comment |

## How to build it

- **The question and the thanks look and behave like #524's route banner:** parchment, above the bottom controls, 20 seconds of play, no time lost while the game is paused. Share its view and its countdown; do not use the `SessionBanner` queue. That queue shows a banner for 60 ticks and drops the oldest when it is full, and the question comes only once.
- **One at a time.** If a route banner shows or a panel is open, the question waits and then gets its full 20 seconds. If a route banner starts while the question shows, the question stays and the route banner waits, never the other way round, because the question comes only once.
- **The card reuses the First steps card's view** without the tax ledger and the net. While it shows, First steps does not.
- **What is met stays met for the session,** as in `refreshFirstSteps`: keep a set and add `met` to it. Ask `world.sailingSteps` once a tick at most, and only while the card is up, because it looks at every building.
- **The card is not saved.** After a load it is gone until "Show me" in "Ships & islands" brings it back (section 6). `sailingSteps` then shows what was done before.
- **Until section 6,** the idle ship's button opens the Routes sheet, and nothing brings the wish back after "Not now". That is fine, because no player can start an island game before section 9.
- `CityUI.swift` has about 490 of its 500 lines on #524. Put the state in one struct in a new file.

## The words

Names and goods come from the four cultures, and German verbs, articles and pronouns follow the crop. So the sentences with a crop in them are written out once per garden, with keys like `placement.wrongClimate.<garden>`. `l10n-check` refuses a German article before a placeholder.

`{tier}` is the culture's name for merchants (`culture.tierNameKey(.merchants)`): merchants, patricians or scholars. `{island}` and `{home}` go through `GameText.townName`. Use `GameText.inSentence` for a tier inside an English sentence. In the catalog they are `%@`, numbered where there are two.

### The same for all cultures

| Where | English | German |
|---|---|---|
| Question, title | A family wants to move up | Eine Familie will aufsteigen |
| Question, main button | Show me {island} | {island} zeigen |
| Question, second button | Not now | Nicht jetzt |
| Card, title | Set sail | Segel setzen |
| Card, collapsed | Set sail 1/4 | Segel setzen 1/4 |
| Card, collapsed, VoiceOver | Set sail, 1 of 4 done | Segel setzen, 1 von 4 erledigt |
| Card, ✕ for VoiceOver | Hide the sailing steps | Segelschritte ausblenden |
| Step 1 | Build a port on {island} | Baue einen Hafen auf {island} |
| Step 1, why | Ships load and unload there. | Dort werden Schiffe be- und entladen. |
| Step 4, why, iPhone and iPad | Tap the port on {island}. | Tippe auf den Hafen von {island}. |
| Step 4, why, Mac | Click the port on {island}. | Klicke auf den Hafen von {island}. |
| Step 4, why, Apple TV | Select the port on {island}. | Wähle den Hafen von {island}. |
| Thanks, title | {tier}, thanks to your ship | {tier}, dank deinem Schiff |
| Thanks, button | Go to the house | Zum Haus |
| Idle ship, title | Your ship is still at anchor | Dein Schiff liegt noch vor Anker |
| Idle ship, text | Goods wait on {island}: 40 wood, 20 planks. | Auf {island} warten Waren: 40 Holz, 20 Bretter. |
| Idle ship, text, nothing in store | It can bring goods home from {island}. | Es kann Waren von {island} heimholen. |
| Idle ship, button | Ships & islands | Schiffe & Inseln |

The canvas has these words on its board `Words`. Name at most three goods for the idle ship, the largest amounts first, with `good.name(counting:)`.

### Hops and beer

| Where | English | German |
|---|---|---|
| Question | They would become {tier}, but there is no beer. Hops don't grow here, but they do on {island}, another island of yours. | Sie würden {tier}, aber es fehlt Bier. Hopfen wächst hier nicht, aber auf {island}, einer deiner Inseln. |
| Step 2 | Plant 2 hop gardens beside it | Lege daneben 2 Hopfengärten an |
| Step 2, why | Join them to the port by road, so the hops reach the ship. | Verbinde sie per Straße mit dem Hafen, damit der Hopfen zum Schiff kommt. |
| Step 3 | Build a port and a brewery in {home} | Baue Hafen und Brauerei in {home} |
| Step 3, why | The brewery turns hops into beer. | Die Brauerei macht aus Hopfen Bier. |
| Step 4 | Bring the hops home | Hol den Hopfen heim |
| Thanks | The first beer from {island}'s hops is here. A family has moved up. | Das erste Bier aus dem Hopfen von {island} ist da. Eine Familie ist aufgestiegen. |

### Grapes and wine

| Where | English | German |
|---|---|---|
| Question | They would become {tier}, but there is no wine. Grapes don't grow here, but they do on {island}, another island of yours. | Sie würden {tier}, aber es fehlt Wein. Trauben wachsen hier nicht, aber auf {island}, einer deiner Inseln. |
| Step 2 | Plant 2 vineyards beside it | Lege daneben 2 Weinberge an |
| Step 2, why | Join them to the port by road, so the grapes reach the ship. | Verbinde sie per Straße mit dem Hafen, damit die Trauben zum Schiff kommen. |
| Step 3 | Build a port and a winery in {home} | Baue Hafen und Kelterei in {home} |
| Step 3, why | The winery turns grapes into wine. | Die Kelterei macht aus Trauben Wein. |
| Step 4 | Bring the grapes home | Hol die Trauben heim |
| Thanks | The first wine from {island}'s grapes is here. A family has moved up. | Der erste Wein aus den Trauben von {island} ist da. Eine Familie ist aufgestiegen. |

### Tea

| Where | English | German |
|---|---|---|
| Question | They would become {tier}, but there is no tea. Tea doesn't grow here, but it does on {island}, another island of yours. | Sie würden {tier}, aber es fehlt Tee. Tee wächst hier nicht, aber auf {island}, einer deiner Inseln. |
| Step 2 | Plant 2 tea gardens beside it | Lege daneben 2 Teegärten an |
| Step 2, why | Join them to the port by road, so the tea leaves reach the ship. | Verbinde sie per Straße mit dem Hafen, damit die Teeblätter zum Schiff kommen. |
| Step 3 | Build a port and a tea house in {home} | Baue Hafen und Teehaus in {home} |
| Step 3, why | The tea house turns tea leaves into tea. | Das Teehaus macht aus Teeblättern Tee. |
| Step 4 | Bring the tea leaves home | Hol die Teeblätter heim |
| Thanks | The first tea from {island}'s tea leaves is here. A family has moved up. | Der erste Tee aus den Teeblättern von {island} ist da. Eine Familie ist aufgestiegen. |

### Coffee

| Where | English | German |
|---|---|---|
| Question | They would become {tier}, but there is no coffee. Coffee doesn't grow here, but it does on {island}, another island of yours. | Sie würden {tier}, aber es fehlt Kaffee. Kaffee wächst hier nicht, aber auf {island}, einer deiner Inseln. |
| Step 2 | Plant 2 coffee groves beside it | Lege daneben 2 Kaffeehaine an |
| Step 2, why | Join them to the port by road, so the coffee cherries reach the ship. | Verbinde sie per Straße mit dem Hafen, damit die Kaffeekirschen zum Schiff kommen. |
| Step 3 | Build a port and a roastery in {home} | Baue Hafen und Rösterei in {home} |
| Step 3, why | The roastery turns coffee cherries into coffee. | Die Rösterei macht aus Kaffeekirschen Kaffee. |
| Step 4 | Bring the coffee cherries home | Hol die Kaffeekirschen heim |
| Thanks | The first coffee from {island}'s coffee cherries is here. A family has moved up. | Der erste Kaffee aus den Kaffeekirschen von {island} ist da. Eine Familie ist aufgestiegen. |

## How to test it

CityCore's tests already prove when each event comes and when each step is met. Do not repeat them; test that the views follow.

**Fixture.** `PortTown` in #524's `BringHomeTestSupport.swift` has two islands, a port on each and a ship. Make it an island game with `world.islandGame = IslandGame(colonyIslandID:)`, a temperate colony and a tropical home, as `TwoIslands.islandGame()` does in CityCore's `HomeRouteTestSupport.swift`. `LuxuryWishTests.swift` shows how to add a full citizen house that lacks only beer.

| What | Test |
|---|---|
| The question | Step until the event. The banner has the texts and two buttons, the game is not paused, and nothing took the focus |
| "Not now" and time | A tap closes it. So do 20 seconds of play; a pause does not count. No card appears, and no banner comes back after a save and load |
| "Show me" | The camera's center is `world.harbour(on:)` of the wish's island, and the card shows |
| "The steps wait for Show me" | A scenario in the spec, only testable here |
| The card | It shows 1 of 4 with a port and a brewery at home. A met step stays met after its building is demolished. ✕ closes it, and it leaves when all four are met |
| A tap on an open step | The camera's center, for each of the four |
| The thanks | The banner names the island `from`; the button centers on the house |
| The idle ship | Set `world.tickCount = 3 * CalendarState.ticksPerYear - 1` and step once. The banner names the goods, and the button opens the Routes sheet |
| The words | All four cultures in both languages, as `BringHomeGermanTests` does. Then `make l10n-check` |

**In the simulator.** `-uiTestIslandGame` starts a new game, and the question comes after at least 15 minutes of play. Add a debug flag, for example `-uiTestSeedWish`: that island game with a full citizen house at home that lacks only the luxury. It works with `-uiTestCulture`. Describe it in the `verify` and `playtest` skills, as task 1.6 did.

Look at it at all four sizes, on an iPad, on the Mac and on Apple TV, in English and German: the longest is the question in German at 375 by 667.
