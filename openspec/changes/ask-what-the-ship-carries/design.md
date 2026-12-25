## Context

`RouteAuthoringOverlay` draws the stops as chips in a line that scrolls sideways. A port's chip opens `ManifestEditorSheet`; a water stop's chip does nothing. `RouteAuthoringViewModel.message` picks the text, and `commit()` refuses fewer than two ports and a leg over land. The manifest is kept per port, not per stop.

#693 adds the "Ports" menu, `RoutePort` with each port's name, and buttons of 44 points. It keeps the chips.

## Goals / Non-Goals

**Goals:** the player sees that a route needs goods, where to set them, and what is set, before a ship sails.

**Non-Goals:** a new goods sheet, editing a route after Commit, names in the route list, a check that the goods make sense.

## Decisions

### D1: A row for each port (option A)

A row holds the port's number, its name, the line of D2 and the "Goods" button, a bordered button with the words "Goods" / "Waren". Only the button opens the sheet; the row itself is not a target.

- *Open the sheet by itself after each port.* It covers the map while the player looks for the next port. Rejected.
- *Guess the goods.* The game would spend money on something the player didn't choose. Rejected.

### D2: What the ship does there

`ManifestEditorModel` gets a second, shorter line for an action, beside `line(for:)`, which the sheet keeps. It uses `Good.name(counting:)` and `GameText.inSentence`, and `ManifestEditorModel.price(of:_:)` for the price.

- One or two actions: a line for each.
- Three or more: the first action, then "and 2 more".
- None: "No goods yet", in the secondary colour.

A long name or line wraps; nothing is cut off.

### D3: A port that is stopped at twice

The manifest belongs to the port. Both rows show the same goods, and a change in one shows in both. That is what the ship does today.

### D4: Only ports in the list

Water stops have nothing to set, and a picked port can bring several of them. The rows number the ports only. Undo keeps working on the last step, as #693 defines it: a tapped water stop, or a picked port with its water stops.

### D5: The message

The first that applies:

1. The last Commit was refused: the reason, as a warning.
2. The last tap was on land: "Ships can't stop on land.", as a warning.
3. Fewer than two ports: "Tap ports and water to add stops."
4. No goods: "What should the ship carry? Tap Goods."
5. A red leg: "A red leg crosses land. Add water stops around it.", not as a warning.
6. Otherwise: "Ready. Tap ports and water to add more stops."

The canvas doesn't show the fifth. Without it the planner would say "Ready." for a route that Commit refuses. Saving goods in the sheet clears a refusal, as a tap on the map does.

### D6: What Commit refuses

`CommitRejection` gets `noGoods`. Commit checks the ports, then the red legs, then the goods. "No goods" means that no port has any action. A route that only unloads is accepted, because a ship can still carry goods from its last route.

### D7: Room for the rows

The rows scroll when they need more height than the panel has: about three rows in portrait and on wide screens, two on an iPhone in landscape. A new row scrolls into view, so the "Goods" button of the port just added is always visible. The map stays free above the panel for the next tap.

Three things that the canvas doesn't show:

- A list that scrolls ends part of the way into a row, so that it doesn't look complete.
- The buttons under the rows stop growing with the text size where the top bar's do. At the largest sizes they would otherwise leave no room for a row.
- On a short screen (an iPhone in landscape) the panel is 320 points wide and stands at the trailing edge. At full width, two rows and the question cover nearly the whole map.

### D8: Texts

| Key | English | German |
|---|---|---|
| `routes.goods` | Goods | Waren |
| `routes.noGoodsYet` | No goods yet | Noch keine Waren |
| `routes.askGoods` | What should the ship carry? Tap Goods. | Was soll das Schiff laden? Tippe auf Waren. |
| `routes.ready` | Ready. Tap ports and water to add more stops. | Fertig. Tippe auf Häfen und Wasser für weitere Halte. |
| `routes.needsGoods` | No goods yet: the ship would sail empty. | Noch keine Waren: Das Schiff würde leer fahren. |
| `routes.goodsAt` | Goods, %@ | Waren, %@ |
| `routes.yourPortOn` | Your port on %@ | Dein Hafen auf %@ |
| `routes.line.load` | Load %lld %@ | %lld %@ laden |
| `routes.line.unload` | Unload %lld %@ | %lld %@ entladen |
| `routes.line.buy` | Buy %lld %@ · %@ each | %lld %@ kaufen · je %@ |
| `routes.line.sell` | Sell %lld %@ · %@ each | %lld %@ verkaufen · je %@ |
| `routes.line.more` | and %lld more | und %lld weitere |

`routes.rivalPort` names a rival's port as today. `routes.yourPort`, with the tile, stays for the route list. Both colours on the panel's glass are chosen for 4.5:1 against the grey measured there on a phone:

- "No goods yet" is #552E00 in light mode (about 4.6 to 5.7:1; the #8A4B00 of the canvas measured 2.7 to 3.3:1). The event chip shares it.
- A warning keeps a red triangle and sets its words in the text colour, because red words measured about 1.5:1. This covers the land tap too.

Two ports of the player on one island show their tile behind the island's name, as in #693's menu. VoiceOver reads "Goods, Your port on Ashford" for the button, with the hint `routes.editStopHint`.

## Determinism

Session state only. CityCore stays untouched and framework-free, and a committed route is the same command as today.

## Risks / Trade-offs

- [A player wants an empty ship to sail, for example to look at an island] → the camera shows every island; the refusal says what is missing.
- [In the sheet, a player picks a good and taps Done without "Add"] → the sheet doesn't change here, but the row still says "No goods yet", and Commit refuses.
- [The panel gets taller and covers more of the map] → the rows scroll after three, or two in landscape.
- [Water stops are only on the map] → they had no function in the list; VoiceOver users lose their labels.
