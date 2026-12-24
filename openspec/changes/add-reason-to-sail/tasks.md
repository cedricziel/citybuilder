Each numbered section from 1 to 11 is one PR. Read `design.md` and the boards it names before the first task.

**Order.** Section 1 comes first. Sections 2 to 6 follow in this order. Section 7 needs 5; section 8 needs 7; section 9 needs 4, 7 and 8; section 10 needs all before it. Section 11 is the last.

**What can start before the canvas is approved:** sections 1 to 6. They change no screen, and no player reaches an island game until section 10. Sections 7 to 11 wait for the approval.

**Who can take what.** "Sonnet" marks sections a Sonnet coder can take without further design. Section 5 (sea path and command) and section 6 (the scripted player) need a stronger model.

Every PR also meets these rules:
- Each scenario has a test named `@Test("scenario: <title in lower case>")`. Tests that already carry the name are changed, not doubled.
- A world that is not an island game stays equal to the one `main` makes. Section 2 adds the test; every later PR keeps it green.
- It changes under 500 lines of Swift in `Sources`. Tests, strings and `design/web` come on top. If it grows past that, it is split at a task boundary and the PR body says so.
- A PR that changes the screen has `## Design` with the canvas link and in-game before and after shots, and `## Design system` with the `design/web` components it changed.

"All four sizes" means 402 by 874, 874 by 402, 375 by 667 and 667 by 375 points.

## 1. PR 1 — A port with its corner over water can be built (Sonnet, start now, about 60 lines)

Bug fix for every game. `World+MaterialCost.swift` looks up the island by the anchor tile in three places, and `GameSession+Ghost.swift:68` in a fourth.

- [ ] 1.1 Tests-first: translate the three new scenarios of "Placement rejected when island materials are short" into failing tests: a port and a shipyard with the anchor over water, allowed, refused with the right shortfall, and shown the same by the ghost. Verify: they fail with `insufficientMaterials`.
- [ ] 1.2 Implement to green: one helper that returns the island of a footprint's first land tile, used in all four places. Verify: the tests pass, and materials are taken from that island.
- [ ] 1.3 Refactor under a green bar, and verify that `make test-scenarios` is clean and the determinism fixture is unchanged.
- [ ] 1.4 Verify in the iOS Simulator with `-uiTestSeedArchipelago`: a port on a north-west shore can be placed.

## 2. PR 2 — Island games and where luxuries grow (Sonnet, about 300 lines)

New: `IslandGame.swift`. Changed: `World.swift`, `World+Fixture.swift`, `World+Placement.swift`, `Terrain.swift`, `packs/core.yaml`, GameDataGen, `PlacementRejectionText.swift`.

- [ ] 2.1 Tests-first: translate every scenario of "Island games", "Home and colony islands", "Garden climates", "Climate band metadata", "Saves from before island games" and the first scenario of "A garden names the island it grows on" into failing tests. Verify: they fail for the missing behaviour.
- [ ] 2.2 Tests-first: record the encoded hash of archipelago games with seeds 0 to 9, a single-island game, Island Rivalry and one chapter on `main`, and pin them. Verify: green before any change.
- [ ] 2.3 Implement to green: the flag, its decoding, and `newGame(…, islandGame:)` with false as its default.
- [ ] 2.4 Implement to green: the garden climates as content (`make gamedata`), the climates of home and colony, and `wrongClimate` after the site rules and before the materials.
- [ ] 2.5 Implement to green: the refusal text with the island's name, English and German. Verify: `make l10n-check` passes.
- [ ] 2.6 Add the debug launch flag `-uiTestIslandGame` and describe it in the `verify` and `playtest` skills. Verify: the playtesting test that checks the flags passes.
- [ ] 2.7 Refactor under a green bar, and verify that `make test-scenarios` is clean and 2.2 is still green.

## 3. PR 3 — A start that leads to the sea (about 250 lines)

Changed: `World+StartSites.swift`, `World+Fixture.swift`, `packs/core.yaml`.

- [ ] 3.1 Tests-first: translate every scenario of "Home town near the coast", "What an island game starts with" and "Start placement independent of difficulty" into failing tests, over seeds 0 to 49. Keep the slow ones under 10 seconds each. Verify: they fail.
- [ ] 3.2 Implement to green: the near tiles of all port sites in one search, and the coast target and filter for the home island (design D3).
- [ ] 3.3 Implement to green: Seafaring, the ship and the colony's stock, with the amounts as content. Section 5 owns the sea path; here a water-only flood fill from the colony's coast finds the ship's tile.
- [ ] 3.4 Refactor under a green bar. Verify: "Every start is fair across seeds" and the starter mine site tests pass for island games too, and 2.2 is still green.
- [ ] 3.5 Verify with `-uiTestIslandGame`: the camera opens on the town with the sea and the ship in view on an iPhone in portrait. If the ship is out of view, say so in the PR; do not move it by hand.

## 4. PR 4 — The import and a house's first luxury (Sonnet, about 200 lines)

Changed: `TownMarket.swift`, `World+Market.swift`, `World+Population.swift`, `TownMarketUI.swift`, `packs/core.yaml`.

- [ ] 4.1 Tests-first: translate every scenario of "Luxury import", "Market prices" and "A house moves up with its first luxury" into failing tests, except the scripted player's, which section 6 owns. Verify: they fail.
- [ ] 4.2 Implement to green: the limits in force for the player (the pack's, or the import's by age) and the import price, used by the quotes, the limit left and the trade. `MarketLedger.left` takes the limit.
- [ ] 4.3 Implement to green: a house takes its first unit from the hub as it moves up. Verify: the "Other games" scenario and 2.2 are green.
- [ ] 4.4 The market section shows Buy for the luxury with no change to its layout. Verify: a view-model test, and a shot in the PR.
- [ ] 4.5 Refactor under a green bar, and verify that `make test-scenarios` is clean.

## 5. PR 5 — Sea paths and "bring home" (stronger model, about 400 lines)

New: `SeaPath.swift`, `World+HomeRoutes.swift`. Changed: `Command.swift`, `World+Commands.swift`, `RouteValidation.swift` (share the segment test).

- [ ] 5.1 Tests-first: translate every scenario of "Sea path between two water tiles" into failing tests. Verify: they fail.
- [ ] 5.2 Implement to green: A* with integer costs and a fixed tie order, then pulling the path straight with the validator's segment test. Verify: the tests pass, and a path across the 300 by 300 map takes under 5 ms in a release build on the CI machine.
- [ ] 5.3 Tests-first: translate every scenario of "What a port can bring home" and "Bring a good home" into failing tests. Verify: they fail.
- [ ] 5.4 Implement to green: the pure query `homeOffer(from:)`, then the command on top of it, there and back, with the second good on the same route.
- [ ] 5.5 @PULLTASK@
- [ ] 5.6 Refactor under a green bar. Verify: `make test-citycore-framework-free` passes, and the determinism fixture gains one `bringHome` and is equal on macOS and Linux.

## 6. PR 6 — A scripted player that sails (stronger model, tests only)

Changed: `PlayerBot+MidGame.swift` and its sweeps. This proves the balance before any screen is built.

- [ ] 6.1 Teach the bot two behaviours for island games: *never sails* (buys the import by hand) and *sails* (port, two gardens, home port, brewery, `bringHome`). It keeps the four tiles of the near mine site free until Mining is known, or it never gets tools.
- [ ] 6.2 Translate the scenario "A player who never sails still advances" into a test on 5 seeds, in the slow suite.
- [ ] 6.3 Run the pacing sweep for Easy, Normal and Hard, 10 seeds each: single island (must be equal to `main`), island game never sailing, island game sailing. Verify: the table is in the PR; the sailing player holds at least twice the merchants of the one who never sails from year 5 on, on Normal.
- [ ] 6.4 Measure the early trip: the bot builds both ports as soon as it can pay for them and brings the colony's wood home. Verify: the PR says at which minute, and whether the town grows faster or slower for it. If it is slower, tell the orchestrator before section 9.

## 7. PR 7 — "Bring hops home" in the port's callout (after approval, about 350 lines)

Boards: `p1-port`, `p1-go`, `p1-none`, `l-port`, `s-port`, `pad-port`. Needs `phone-thumb-bar` PR 4b. Works in every archipelago game, old saves included.

- [ ] 7.1 Tests-first: translate every scenario of "Bring home from a port" and "A new home route is announced" into failing CityUI tests. Verify: they fail.
- [ ] 7.2 Implement to green: the callout's model from `homeOffer(from:)`: main button, other goods, what stands in the way.
- [ ] 7.3 Implement to green: the banner with the seconds to the first load, Follow ship and Undo. Following stops at the first touch, pinch or key.
- [ ] 7.4 Strings in English and German; `make l10n-check` passes.
- [ ] 7.5 `design/web`: `Inspector` gets the port's button, new `RouteBanner`, both with previews. Verify: `npm run typecheck` and `npm run build` pass.
- [ ] 7.6 Verify at all four sizes, on an iPad and on the Mac: it matches the boards, the button is at least 44 points tall, and VoiceOver reads the good, the amount and the island. Count the taps in the PR: 2.

## 8. PR 8 — "Ships & islands" (Sonnet after approval, about 350 lines)

Boards: `p1-list`, `l-list`, `s-list`. Needs `phone-thumb-bar` PR 3.

- [ ] 8.1 Tests-first: translate every scenario of "Ships and islands" and the changed "Routes button and route list" into failing tests. The wish row comes with section 9.
- [ ] 8.2 Implement to green: the list's model from the snapshot, then the view in place of the Routes sheet, with today's route rows and "Plan a route yourself".
- [ ] 8.3 Implement to green: the island's name in the iPhone's top row opens it, and the menu button elsewhere. If the canvas says no to the first, only the menu button.
- [ ] 8.4 Strings in both languages. `design/web`: new `IslandList`; change `StatusPill`. Verify: as in 7.4 and 7.5.
- [ ] 8.5 Verify at all four sizes, on an iPad, on the Mac and on Apple TV: the longest German names fit, and the list scrolls.

## 9. PR 9 — The question, the steps and the thanks (after approval, about 450 lines)

Boards: `p1-ask`, `p1-steps`, `p1-beer`, `l-ask`, `s-ask`. If it passes 500 lines, 9.4 becomes its own PR.

- [ ] 9.1 Tests-first: translate every scenario of "A house asks for the luxury", "A ship that waits too long", "Sailing steps" and "The first merchants after sailing" into failing tests. Verify: they fail.
- [ ] 9.2 Implement to green: the pure query for the wish, and the record in the save of what the player was asked and told.
- [ ] 9.3 Implement to green: the banner with its two buttons, the wish row in the list, and the idle ship's banner.
- [ ] 9.4 Implement to green: the sailing steps in the First steps card's view and place.
- [ ] 9.5 Implement to green: the banner for the first merchants after sailing.
- [ ] 9.6 Strings in both languages. `design/web`: new `SailingSteps`; change `SessionBanner` if it gains buttons. Verify: as in 7.4 and 7.5.
- [ ] 9.7 Verify in the simulator: "Not now" is followed by silence for a whole game year, and the wish is in the list.

## 10. PR 10 — New Game speaks of islands (Sonnet after approval, about 120 lines)

Boards: `p1-new`. From this PR on players can start an island game. The dialog still opens on "One island".

- [ ] 10.1 Tests-first: translate the scenarios of "New Game offers rival towns" except "A new game opens on Islands", and "The tile says where" and "Other games keep the price" of "A garden names the island it grows on", into failing tests.
- [ ] 10.2 Implement to green: the picker "World", its line, and `islandGame: true` for a sandbox among islands. The garden's tile names the colony.
- [ ] 10.3 Strings in both languages. `design/web`: `NewGameDialog`, `BuildTray`. Verify: as in 7.4 and 7.5.
- [ ] 10.4 Run `playtests/2026-12-24-reason-to-sail-script.md` with the newcomer and the trader. Verify: the reports are in `playtests/`, and the orchestrator decides what to change before section 11.

## 11. PR 11 — Islands by default (tiny, last)

Starts only when the gate in design "Performance" is met and the owner agrees.

- [ ] 11.1 Performance readings from the Mac and the owner's iPhone are in the PR body — DEFERRED (requires an iPhone)
- [ ] 11.2 Tests-first: "A new game opens on Islands". Implement to green: the dialog's default and `cancel()`.
- [ ] 11.3 Run the playtest script with five fresh testers, on the default. Verify: at least four have a working route within an hour and can say why.

## Workflow follow-up

- After each merge, republish the changed components to the design system from `design/web`, with the steps in `design/web/scripts/design-system/README.md`.
- Ask the owners of #439 and #440 to make the changes in design D2.
- After section 11, archive this change. `platform-shells` / "New Game offers rival towns" and "Routes button and route list" and `world-terrain` / "Fair start sites" are replaced whole, so compare them with `main` first.
