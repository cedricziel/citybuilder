Each numbered section is one PR. Read `design.md` and the boards it names before the first task.

**Order.** The port fix goes first, in another thread: a port or shipyard whose corner lies over water is refused today. This change needs it merged before section 3. Then the sections follow in number order. Sections 11 to 15 came out of the first playtest and go before section 10, which stays the last.

| Section | PR | Needs | Canvas | Sonnet |
|---|---|---|---|---|
| 1 | Island games and where luxuries grow | – | no | yes |
| 2 | The coastal start | 1 | no | yes, with `design.md` D3 and D4 |
| 3 | Sea paths and home routes, in CityCore | port fix | no | no, stronger model |
| 4 | "Bring hops home" in the port's callout | 3, `phone-thumb-bar` PR 4b | yes | yes |
| 5 | The house asks, the sailing steps | 1, 4 | yes | yes |
| 6 | "Ships & islands" | 4, 5, `phone-thumb-bar` PR 3 | yes | yes |
| 7 | The import and a house's first luxury | 1 | no | yes |
| 8 | A scripted player that sails | 2, 3, 7 | no | no, stronger model |
| 9 | New Game offers Islands | all above | yes | yes |
| 10 | Islands by default | 9, 11 to 14, readings | yes | yes |
| 11 | The first citizens ask and keep a beer, in CityCore | 9 | no | yes |
| 12 | The words for it, and the research in the steps | 11 | no, words only | yes |
| 13 | A neighbour orders only what a ship can bring | – | no, words only | yes |
| 14 | Ports by name in the route planner | – | yes | yes |

The canvas is approved (option A), so no section waits for it. A comment from the owner on the canvas overrides the approval, so read the comments before starting a section marked "yes". Section 1 can start at once, and so can section 3 up to the point where it needs the port fix. Section 7 can start as soon as section 1 is merged, side by side with section 2. No player reaches an island game before section 9; until then a debug launch flag starts one.

Every PR also meets these rules:
- Each scenario has a test named `@Test("scenario: <title in lower case>")`. Tests that already carry the name are changed, not doubled.
- A world that is not an island game stays equal to the one `main` makes. Section 1 adds the test, and every later PR keeps it green.
- It changes under 500 lines of Swift in `Sources`. Tests, strings and `design/web` come on top. If it grows past that, it is split at a task boundary and the PR body says so.
- A PR that changes the screen has `## Design` with the canvas link and in-game before and after shots, and `## Design system` with the `design/web` components it changed.

"All four sizes" means 402 by 874, 874 by 402, 375 by 667 and 667 by 375 points.

## 1. PR 1 — Island games and where luxuries grow (about 300 lines)

New: `IslandGame.swift`. Changed: `World.swift`, `World+Fixture.swift`, `World+Placement.swift`, `Terrain.swift`, `packs/core.yaml`, GameDataGen, `PlacementRejectionText.swift`.

- [x] 1.1 Tests-first: record the encoded hash of archipelago games with seeds 0 to 9, a single-island game, Island Rivalry and one chapter on `main`, and pin them. Verify: green before any change.
- [x] 1.2 Tests-first: translate every scenario of "Island games", "Home and colony islands", "Garden climates", "Climate band metadata", "Saves from before island games" and "Hops name Kelpwall" into failing tests. Verify: they fail for the missing behaviour.
- [x] 1.3 Implement to green: the flag, its decoding, and `newGame(…, islandGame:)` with false as its default.
- [x] 1.4 Implement to green: the garden climates as content (`make gamedata`), the climates of home and colony, and `wrongClimate` after the site rules and before the materials.
- [x] 1.5 Implement to green: the refusal text with the island's name, English and German. Verify: `make l10n-check` passes.
- [x] 1.6 Add the debug launch flag `-uiTestIslandGame` and describe it in the `verify` and `playtest` skills. Verify: the playtesting test that checks the flags passes.
- [x] 1.7 Refactor under a green bar, and verify that `make test-scenarios` is clean and 1.1 is still green.

## 2. PR 2 — The coastal start (about 250 lines)

Changed: `World+StartSites.swift`, `World+Fixture.swift`, `packs/core.yaml`.

- [x] 2.1 Tests-first: translate every scenario of "Home town near the coast", "What an island game starts with" and "Start placement independent of difficulty" into failing tests, over seeds 0 to 49. Keep each under 10 seconds. Verify: they fail.
- [x] 2.2 Implement to green: the free port sites, and the coast target and filter for the home island (design D3).
- [x] 2.3 Implement to green: Seafaring, the ship and the colony's stock, with the amounts as content. A flood fill over water from the colony's coast finds the ship's tile.
- [x] 2.4 Refactor under a green bar. Verify: "Every start is fair across seeds" and the starter mine site tests pass for island games too, and 1.1 is still green.
- [x] 2.5 Verify with `-uiTestIslandGame`: on an iPhone in portrait the camera opens on the town. Say in the PR whether the sea and the ship are in view.

## 3. PR 3 — Sea paths and home routes (about 450 lines)

New: `SeaPath.swift`, `World+HomeRoutes.swift`. Changed: `Command.swift`, `World+Commands.swift`, `RouteValidation.swift` (share the segment test), `Systems/ShipTick.swift`, `World+Supply.swift`, `SeaTransport.swift` (the mark on a route). If it passes 500 lines, "A port gathers for its home route" becomes its own PR.

- [x] 3.1 Tests-first: translate every scenario of "Sea path between two water tiles" into failing tests. Verify: they fail.
- [x] 3.2 Implement to green: A* with integer costs and a fixed tie order, then pulling the path straight with the validator's segment test. Verify: a path across the 300 by 300 map takes under 5 ms in a release build.
- [x] 3.3 Tests-first: translate every scenario of "What a port can bring home" and "Bring a good home" into failing tests, with one that a save without the mark loads ordinary routes. Verify: they fail.
- [x] 3.4 Implement to green: the pure query `homeOffer(from:)`, then the command on top of it, there and back, with a second good on the same route.
- [x] 3.5 Tests-first, then implement to green: "A home route keeps moving". An ordinary route keeps today's code path. Verify: every existing ship and route test passes unchanged.
- [x] 3.6 Tests-first, then implement to green: "A port gathers for its home route", with the supply carriers that exist.
- [x] 3.7 Refactor under a green bar. Verify: `make test-citycore-framework-free` passes, and the determinism fixture gains one `bringHome` and is equal on macOS and Linux.
- [x] 3.8 Tests-first, then implement to green: "Ships keep to the water", for ordinary routes and returning ships too. In a PR of its own. Verify: a route that never touched land sails as before, and the determinism fixture is unchanged.

## 4. PR 4 — "Bring hops home" in the port's callout (about 400 lines)

Boards: `p1-port`, `p1-go`, `p1-run`, `p1-none`, `l-port`, `s-port`, `s-run`, `pad-port`. Works in every archipelago game, old saves included.

- [x] 4.1 Tests-first: translate every scenario of "Bring home from a port", "A port shows and stops its home route", "A port leads past what stands in the way", "Show me lands where a port can stand" and "A new home route is announced" into failing tests. Verify: they fail.
- [x] 4.2 Implement to green: the callout's model from `homeOffer(from:)`: what sails, Stop, the main button, other goods, and what stands in the way in plain text.
- [x] 4.3 Implement to green: the site a "Show me" leads to, as a pure query in CityCore, for a port and a shipyard. With it, all else the callout and its banner ask CityCore: what sails already, what the only ship is busy with, the time to the first load, and a command that takes one good off again.
- [x] 4.4 Implement to green: the banner with the seconds to the first load, Follow ship and Undo. Following stops at the first touch, pinch or key.
- [x] 4.5 Strings in English and German; `make l10n-check` passes.
- [x] 4.6 `design/web`: `Inspector` gets the port's states, new `RouteBanner`, both with previews. Verify: `npm run typecheck` and `npm run build` pass.
- [x] 4.7 Verify at all four sizes, on an iPad and on the Mac: it matches the boards, buttons are at least 44 points tall, and VoiceOver reads the good, the amount and the island. Count the taps in the PR: 2 to start, 2 to stop.

## 5. PR 5 — The question, the steps and the thanks (about 450 lines)

Boards: `p1-ask`, `p1-steps`, `p1-order`, `p1-beer`, `p1-idle`, `l-ask`, `s-ask`. If it passes 500 lines, 5.4 becomes its own PR. The wish row of the list comes with section 6. Read `section-5-brief.md` first: what feeds which view, the words in both languages, and how to test each.

- [x] 5.1 Tests-first: translate every scenario of "A house asks for the luxury" except "Not now leaves a way back", of "Sailing steps" except "A closed card comes back", and of "The first merchants after sailing" and "A ship that waits too long" except its last, into failing tests. Verify: they fail.
- [x] 5.2 Implement to green: the pure query for the wish, and the record in the save of what the player was asked and told.
- [x] 5.3 Implement to green: the question's banner with its two buttons, and the idle ship's banner. Until section 6 the latter opens the Routes sheet.
- [x] 5.4 Implement to green: the sailing steps in the First steps card's view and place. Each step reads the world by itself, so the order does not matter. CityCore's part, `World.sailingSteps`, is done.
- [x] 5.5 Implement to green: the banner for the first merchants after sailing.
- [x] 5.6 Strings in both languages. `design/web`: new `SailingSteps`; change `SessionBanner` if it gains buttons. Verify: as in 4.5 and 4.6.
- [x] 5.7 Verify in the simulator: "Not now" is followed by a whole game year without another question.

## 6. PR 6 — "Ships & islands" (about 350 lines)

What feeds what, the words in both languages and how to test it: `section-6-brief.md`.

Boards: `p1-list`, `p1-lrun`, `l-list`, `s-list`.

- [x] 6.1 Tests-first: translate every scenario of "Ships and islands", the changed "Routes button and route list", and the three that section 5 left out into failing tests. Verify: they fail.
- [x] 6.2 Implement to green: the list's model from the snapshot, then the view in place of the Routes sheet, with the wish, the islands, the ships with Stop, today's route rows and "Plan a route yourself".
- [x] 6.3 Implement to green: the island's name in the iPhone's top row opens it, and a menu button elsewhere. This changes "Top row on iPhone" of `phone-thumb-bar`: if that change is archived by then, modify the requirement here; if not, change it there.
- [x] 6.4 Strings in both languages. `design/web`: new `IslandList`; change `StatusPill`. Verify: as in 4.5 and 4.6.
- [ ] 6.5 Verify at all four sizes, on an iPad, on the Mac and on Apple TV: the longest German names fit, and the list scrolls.

## 7. PR 7 — The import and a house's first luxury (about 200 lines)

Changed: `TownMarket.swift`, `World+Market.swift`, `World+Population.swift`, `TownMarketUI.swift`, `packs/ages.yaml` and the generator's model of an age.

- [x] 7.1 Tests-first: translate every scenario of "Luxury import", "Market prices" and "A house moves up with its first luxury" into failing tests, except the scripted player's, which section 8 owns. Verify: they fail.
- [x] 7.2 Implement to green: `marketQuote(_:)` alone decides the prices and the limits in force for the player (the pack's, or the import's by age). The quotes carry the limits, and the limit left and the trade read them there. A world without an island game quotes as before.
- [x] 7.3 Implement to green: a house takes its first unit from the hub as it moves up. Verify: "Other games let every ready house move up" and 1.1 are green.
- [ ] 7.4 The market section shows Buy for the luxury with no change to its layout. Verify: a view-model test, and a shot in the PR.
- [x] 7.5 Refactor under a green bar, and verify that `make test-scenarios` is clean.

## 8. PR 8 — A scripted player that sails (tests only)

Changed: `PlayerBot+MidGame.swift` and `PlayerBotTestSupport.swift`; new: `PlayerBot+Islands.swift`, `IslandRun.swift` and `IslandGameSweepTests.swift`. It proves the balance before a player meets it.

- [x] 8.1 Teach the bot two behaviours for island games: *never sails* (buys the import by hand) and *sails* (port, two gardens, home port, brewery, `bringHome`). It keeps the four tiles of the near mine site free until Mining is known, or it never gets tools.
- [x] 8.2 Find out why the sailor missed 40 merchants on 2 of 5 seeds, before any number changes (design, D6: the script ran out of tools and bread).
- [x] 8.3 Translate the four gates of D6 into tests on seeds 0 to 4 on Normal, in the slow suite: "A player who never sails still advances", "Sailing solves the wish for the luxury", "Sailing costs no merchants". The first gates (1.5 times the merchants with the import held at 3, and never behind on any seed) measured the script; D6 has the reason and the numbers.
- [x] 8.4 Play Easy, Normal and Hard, 10 seeds each, sailing and never sailing, as a report without gates. The games without islands must be equal to `main`. Verify: the table is in the PR.
- [x] 8.5 Report the market taps a minute at 1× of the player who only buys, for each age, with the buttons the market has. If 24 a season is a chore, propose a standing order for the import, not a smaller amount.
- [x] 8.6 No number in `packs/ages.yaml` changes. Tools and bread hold a town back after beer: #598, for the balance work.

## 9. PR 9 — New Game offers Islands (about 120 lines)

Boards: `p1-new` for the dialog; `p1-tile`, `s-tile` and `p1-ways` for the garden's tile. From here on players can start an island game. The dialog still opens on "One island".

**Saves count from here on.** Until this section, `IslandGame` may gain a field without a default, because no player has such a save. Once this section ships, every new field needs a default for saves without it, and a test that loads one.

- [x] 9.1 Tests-first: translate the scenarios of "New Game offers rival towns" except "A new game opens on Islands", and "The tile says where" and "Other games keep the price", into failing tests. Verify: they fail.
- [x] 9.2 Implement to green: the picker "World", its line, and `islandGame: true` for a sandbox among islands. The garden's tile names the colony ("On Kelpwall", "Auf Kelpwall") as plain text on the line where a locked tile names its technology, without the price's dark label. It keeps its colours, has no lock and can be picked. A long name shrinks to fit.
- [x] 9.3 Strings in both languages. `design/web`: `NewGameDialog`, `BuildTray`. Verify: as in 4.5 and 4.6.
- [ ] 9.4 Run `playtests/2026-12-24-reason-to-sail-script.md` with the newcomer and the trader. Verify: the reports are in `playtests/`, and the orchestrator decides what to change before section 10.
  - Run A (newcomer, iPhone, 0.2.21, 25 December 2026) failed: citizens from minute 5, no question in an hour, two neighbours' orders missed for want of a port, and a route given up because the rival's port could not be found. Sections 11 to 15 are the answer. A runs again and B and C start once 11, 12 and 15 are in the build.
  - **Open question: does sailing feel worth it?** A scripted player who buys beer by hand every season has more merchants than one who only sails: 39.2 against 30.7 on average in years 6 to 8, on Normal (`add-regular-delivery`, D1). That costs money and attention every season, so it stays for now. Watch whether testers with a working route go on buying by hand, ask which of the two they would rather do and why, and put the answers in the report. Ask it again in 10.3.

## 10. PR 10 — Islands by default (a few lines, last)

Starts only when the gate in design "Performance" is met and the owner agrees.

- [ ] 10.1 The gate is met: the readings from the owner's iPhone, on a release that holds #499 and #545, are in the PR body — DEFERRED (requires an iPhone). Readings from before those two fixes don't count.
- [ ] 10.2 Tests-first: "A new game opens on Islands". Implement to green: the dialog's default and `cancel()`.
- [ ] 10.3 Run the playtest script with five fresh testers, on the default. Verify: at least four have a working route within an hour and can say why.

## 11. PR 11 — The first citizens ask and keep a beer (CityCore, about 100 lines)

New: `World+CitizensLuxury.swift`. Changed: `World+Population.swift`, `World+LuxuryWish.swift`, `World+CultureSignatures.swift`. Design D11.

- [ ] 11.1 Tests-first: translate the scenarios of "Citizens keep one of their luxury" and "A kept luxury pays and counts", and the changed ones of "A house asks for the luxury" and "The first luxury after sailing", into failing tests. Verify: they fail.
- [ ] 11.2 Implement to green: a house asks once the player has three of citizens; a house takes one unit after the merchants and the ready houses; it pays for it and moves up with it.
- [ ] 11.3 The scripted player buys the import as soon as a house has asked. Verify: the gates of D6 hold, and the table of D11 is repeated with the final code.
- [ ] 11.4 Verify: 1.1 is green, so other games are untouched, and an island save from before this change asks at the next tick if it has three houses of citizens.

## 12. PR 12 — The words for it (CityUI, about 80 lines)

Changed: `Localizable.xcstrings`, `SailingWords.swift`, `GameSession+SailingSteps.swift`, `GameSession+SailingNotes.swift`, `GameSession+ShipsList.swift`, `InspectorView.swift`, and one value in `WorldSnapshot.swift`. No new view: the banner, the card and the house's card keep their approved looks.

- [ ] 12.1 Tests-first: the question, the thanks, "A step opens the build tray", and the house card's line, in both languages. Verify: they fail.
- [ ] 12.2 Implement to green, with the words below for all four cultures. Verify: `make l10n-check` passes, and the longest German text fits the banner at 375 points.
- [ ] 12.3 Implement to green: "Show me" and a tap on a step open the build tray at the missing building, with the port's own "Show me" (design D15).
- [ ] 12.4 `design/web`: the texts in `SessionBanner`. Verify: as in 4.6.

| Where | English | German |
|---|---|---|
| Question, title | Your first citizens want beer | Deine ersten Bürger wollen Bier |
| Question, text | With beer they pay more tax, and later they can move up. Hops don't grow here, but they do on Kelpwall, another island of yours. | Mit Bier zahlen sie mehr Steuern und können später aufsteigen. Hopfen wächst hier nicht, aber auf Kelpwall, einer deiner Inseln. |
| Thanks, title | Beer, thanks to your ship | Bier, dank deinem Schiff |
| Thanks, text | The first beer from Kelpwall's hops is here. This family now pays more tax. | Das erste Bier aus dem Hopfen von Kelpwall ist da. Diese Familie zahlt jetzt mehr Steuern. |
| The house's card, without beer | Beer would bring $2 more tax | Bier brächte $2 mehr Steuern |
| The house's card, with it | Has beer: $2 more tax | Hat Bier: $2 mehr Steuern |

"Citizens" and the good are the names of the player's culture.

## 13. PR 13 — A neighbour orders only what a ship can bring (about 60 lines)

Changed: `World+Orders.swift`, `OrdersBoardModel.swift`, `SessionBanner.swift`, `Localizable.xcstrings`. Design D12; the requirements are in `add-orders`.

- [ ] 13.1 Tests-first: "A rival asks only when a ship can deliver" in CityCore, "A neighbour's offer says that it goes by ship" in CityUI. Verify: they fail.
- [ ] 13.2 Implement to green. Verify: the determinism fixture and the order sweep, and say in the PR what moved.
- [ ] 13.3 Words: "By ship to %@. Offer ends with %@" / "Per Schiff nach %@. Angebot gilt bis Ende %@", and in the banner "By ship." / "Per Schiff."

## 14. PR 14 — Ports by name in the route planner (about 150 lines)

Board: `p1-ports` on the canvas. Changed: `RouteAuthoring.swift`, `RouteAuthoringOverlay.swift`, `RouteSession.swift`. Design D13.

- [ ] 14.1 Tests-first: "A rival's port is picked by name" and "A picked port brings its water stops". Verify: they fail.
- [ ] 14.2 Implement to green: the list from the snapshot, the stops from `World.seaPath`, and an Undo that takes a picked port back whole.
- [ ] 14.3 Words "Ports" / "Häfen". `design/web`: the planner's panel. Verify: as in 4.5 and 4.6, with buttons of at least 44 points at 375 points in German.

## 15. PR 15 — The first load needs no library (CityCore, a few lines)

Stands on 11 and merges with it. Changed: `IslandGame.swift`; the scripted player sails once a house has asked. Design D14.

- [ ] 15.1 Tests-first: "The first load's technologies are known" and "The first load needs no library", for all four cultures. Verify: they fail.
- [ ] 15.2 Implement to green: a new island game knows what unlocks its port, garden and workshop. Verify: 1.1 is green, so other games are untouched, and an island save keeps its research.
- [ ] 15.3 One sweep with 11 on kramkiste: Normal, Hard and Easy, seeds 0 to 9, buying and sailing. If a gate of D11 fails, 11 alone. Verify: the measured numbers replace the estimates in D11 and D14 before either PR merges.

## Workflow follow-up

- After each merge, republish the changed components to the design system from `design/web`, with the steps in `design/web/scripts/design-system/README.md`.
- Ask the owners of #439 and #440 to make the changes in design D2.
- After section 10, archive this change. "New Game offers rival towns", "Routes button and route list" and "Fair start sites" are replaced whole, so compare them with `main` first.
