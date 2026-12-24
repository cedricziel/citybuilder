# Brief for section 6: "Ships & islands"

For whoever builds the list. The rules are in `specs/platform-shells/spec.md` ("Routes button and route list", "Ships and islands", and the last scenario of "A ship that waits too long"). If this brief and the spec disagree, the spec wins.

The simulation part is done. The list reads two queries, and its buttons use commands that exist.

**You need on your branch:** the pull request that adds this brief, #524 (`showHarbour`, `stopHomeRoute`, `followShip`, the port's words) and section 5 (the sailing steps card). #518 is on main.

## What feeds what

| To show | Read | A tap does |
|---|---|---|
| The wish, first row | `world.luxuryWish`; nil hides the row | Close the list, `showHarbour(on: wish.islandID)`, show the steps card |
| The islands | `world.islandPlaces`, already in the list's order | Close the list, center on `focus` |
| The ships | `world.ships` of the player in ID order, `world.shipErrands[id]` | Close the list, follow the ship |
| "Stop" in a ship's row | the errand's `route`, when `world.routes[route]?.isHomeRoute` | `stopHomeRoute(route)`; the list stays open |
| The routes | `RouteListViewModel.rows`, as today | Pause, Resume, Assign and Delete, as today |
| "Plan a route yourself" | nothing | Close the list, `beginRouteAuthoring()` |

`IslandPlace` has the owner, `isHome`, `residents`, `growsLuxury`, `hasTownCenter` and `focus`. The names are not in it:

- The player's island: `PortHomeSection.islandName(_:in:)`.
- A rival's island: the rival's `displayName`. Use it in the ship rows too, so an island has one name in the whole list.

`ShipErrand` has four cases:

| Case | When | Row |
|---|---|---|
| `atAnchor(portsMissingOn:)` | No route | "At anchor", and which islands need a port |
| `sailing(from:to:route:)` | On the way to the next port | The cargo, `from` and `to`. `from` is nil when the ship carries nothing it loads there: when it is empty, or on its way to a new route's first stop. Then only `to` |
| `inPort(on:route:)` | Loading or unloading | The cargo and the island |
| `turningBack` | Its route ended or broke | That it heads for the nearest port |

A paused route keeps its errand. Read `world.routes[route]?.state` and put "Paused" in front.

**Never look up a building's island by its anchor.** A port's anchor can lie in the sea. Both queries use the whole footprint.

## Boards

[Citybuilder: a reason to sail](https://claude.ai/artifact/3QRYCMAC36bYP4JNG254e4), approved with option A. It had no comments on 2026-12-24; read them again before you start, because a comment from the owner overrides the approval.

| Board | Shows |
|---|---|
| `p1-list` | After "Not now": the wish, four islands, a ship at anchor |
| `p1-lrun` | Hops sail: no wish, "Stop" in the ship's row |
| `l-list`, `s-list` | Landscape and small iPhone; the list scrolls |

The boards say "64 people". Use the string the game has, `count.resident`.

## How to build it

- **It takes the place of the Routes sheet:** the same `routesPresented` and the same sheet, with a new title and new sections above today's. Order: the wish, "Islands", "Ships" with "Plan a route yourself" at its end, then "Routes".
- **A home route that sails has no row under "Routes".** Its ship's row says what it does and stops it. A home route without a ship, or a paused or broken one, keeps its row. Without rows the section is gone, and "No routes yet." with it.
- **Build the rows in a model** that takes a `World` and returns plain values, as `PortHomeSection.make` does. Then the tests need no view.
- **Ask each query once a tick at most, and only while the list is open.** Both look at every building.
- **`showsRoutesButton` runs every frame.** Keep its cheap checks first. Count the player's town centers next, and ask `islandPlaces` for two places with `hasTownCenter` only when there are two or more.
- **`followShip` follows the banner's ship.** Give it the ship as a parameter.
- **"Stop" while the game is paused:** the order waits. #524 shows that at the port with `isStopping`; do the same here.
- **After a load** the steps card is gone. The wish row brings it back, and after ✕ too.
- `CityUI.swift` is near its 500 lines. Put the list in new files.

### The way in

- **iPhone in portrait:** the island's name in the top row is a button when `showsRoutesButton` is true, with a chevron. Then "Routes" leaves the More menu. Otherwise the name stays text.
- **Everywhere else:** the ferry button and the More menu entry stay where they are, now called "Ships & islands". On iPad and Mac the island's name keeps opening the stocks.
- **The tap area is 44 points high.** The row is 44 points high, so use all of it. Money never shortens; the island's name still gives way first.
- **VoiceOver** reads the top row as one label today. The button needs its own, and the rest of the row keeps the other values.
- **`phone-thumb-bar` says the top row has no controls,** in the requirement "Top row on iPhone" and its scenario "The top row holds no controls". That change is not archived on 2026-12-24, so change both there, in the same pull request.

## The words

`{island}` and `{home}` are names as above. `{cargo}` is a list like "40 hops, 20 planks" from `PortHomeSection.amount`. In the catalog they are `%@`, numbered where there are two.

### The same for all cultures

| Where | English | German |
|---|---|---|
| Title, menu button | Ships & islands | Schiffe & Inseln |
| Wish, title | Your {tier} want {good} | Deine {tier} wollen {good} |
| Wish, button | Show | Zeigen |
| Wish, button for VoiceOver | Show me {island} | {island} zeigen |
| Section | Islands | Inseln |
| Home | Home · {residents} | Heimat · {residents} |
| Another island, lived in | {residents} | {residents} |
| Another island, nobody there | Your island | Deine Insel |
| Rival's island | Rival · buys and sells at its port | Nachbarstadt · kauft und verkauft im Hafen |
| Section | Ships | Schiffe |
| Ship | Ship 1 | Schiff 1 |
| At anchor | At anchor | Vor Anker |
| At anchor, one port missing | At anchor. {island} needs a port. | Vor Anker. {island} braucht einen Hafen. |
| At anchor, two ports missing | At anchor. {home} and {island} need a port. | Vor Anker. {home} und {island} brauchen einen Hafen. |
| Sailing with cargo | {cargo}, from {island} to {home} | {cargo}, von {island} nach {home} |
| Sailing empty | Empty, on its way to {island} | Leer, unterwegs nach {island} |
| In port with cargo | {cargo}, in port on {island} | {cargo}, im Hafen von {island} |
| In port, empty | Empty, in port on {island} | Leer, im Hafen von {island} |
| Turning back | On its way to the nearest port | Unterwegs zum nächsten Hafen |
| Stop | Stop | Stoppen |
| Plan, title | Plan a route yourself | Route selbst planen |
| Plan, text | Several stops, or trade with rivals | Mehrere Halte oder Handel mit Nachbarstädten |

- `{tier}` is `culture.tierNameKey(.citizens)`, a plural in every culture: citizens, artisans or craftsmen. `{good}` is the luxury. Use `GameText.inSentence` for both.
- "Stop" for VoiceOver is `a11y.homeStop`, which exists.
- When `from` and `to` are the same island, use the "on its way" form with the cargo in place of "Empty".
- German says "Nachbarstadt", never "Rivale": `l10n-check` refuses it.

### Per crop

Written out once per garden, because the verb follows the crop.

| Crop | Where | English | German |
|---|---|---|---|
| Hops | Wish | Hops grow on {island} | Hopfen wächst auf {island} |
| Hops | Island | hops grow here | hier wächst Hopfen |
| Grapes | Wish | Grapes grow on {island} | Trauben wachsen auf {island} |
| Grapes | Island | grapes grow here | hier wachsen Trauben |
| Tea | Wish | Tea grows on {island} | Tee wächst auf {island} |
| Tea | Island | tea grows here | hier wächst Tee |
| Coffee | Wish | Coffee grows on {island} | Kaffee wächst auf {island} |
| Coffee | Island | coffee grows here | hier wächst Kaffee |

The island's note follows its line after " · ", when `growsLuxury` is true and the island is the player's: "Your island · hops grow here".

## How to test it

`ShipsAndIslandsTests.swift` in CityCore proves the order of the islands, the residents, where the crop grows, and every errand. Do not repeat that; test the rows and what a tap does.

**Fixture.** The same as for section 5: `PortTown` as an island game, with a ship. Set `world.ships[id]` for a ship with cargo.

| What | Test |
|---|---|
| "Not now leaves a way back" | The wish is the first row. Its button closes the list, moves the camera and shows the steps card |
| "A closed card comes back" | After ✕, the same button shows the card with what is met now |
| "The ship's row says what is missing" | One port missing, two missing, none missing, in both languages |
| "An island is two taps away" | A tap closes the list and the camera's center is `focus` |
| "A ship says what it does" | 40 hops on the way to Ashford; empty; in port; turning back; paused |
| "The list stops a route" | One `deleteRoute` command, and the list stays open |
| "A home route that sails is listed once" | Its ship's row has "Stop" and there is no route row; without its ship the route row is back |
| "Routes button needs a port, ship or route" | Each condition alone, town centers on two islands among them |
| "A list in a one-island game" | No button in the top row, no menu entry |
| Following | A tap on a ship's row follows that ship, not the banner's |
| The words | All four cultures in both languages. Then `make l10n-check` |

**In the simulator.** The debug flag that section 5 adds shows the wish. For "Stop", start a route from the colony's port. For rivals and four islands, `-uiTestIslandGame` is enough.

Look at it at all four phone sizes, on an iPad, on the Mac and on Apple TV, in English and German. The longest line is "Vor Anker. {home} und {island} brauchen einen Hafen." at 375 by 667: let it wrap, do not cut it. On Apple TV every row and every "Stop" needs focus.
