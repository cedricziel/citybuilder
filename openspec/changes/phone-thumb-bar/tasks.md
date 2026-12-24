Each numbered section is one PR. Read `design.md` and the boards it names before the first task. Build the PRs in this order: section 2 (PR 2), 3 (PR 2b), 4 (PR 3), then 5, 6 and 7 (PRs 4a, 4b, 4c) in any order. Sections 3 and 4 can swap. Section 1 is done.

Every PR also meets these rules:
- Each scenario has a test named `@Test("scenario: <title in lower case>")`. Tests that already carry the name are changed, not doubled.
- It changes the game only where `HUDLayout.isPhone` is true.
- Its PR body has `## Design` with the canvas link and in-game before and after shots, and `## Design system` with the `design/web` components it changed.
- It changes under 500 lines of Swift in `Sources`. Tests, strings and `design/web` come on top. If it grows past that, it is split at a task boundary and the PR body says so.

"All four sizes" means 402 by 874, 874 by 402, 375 by 667 and 667 by 375 points: an iPhone 17 or 16 Pro and an iPhone SE simulator, each in both orientations.

## 1. M1 — What v0.2.14 already has

- [x] 1.1 Every MODIFIED requirement of this change starts from the text on `main` at v0.2.14 (#455, #458, #462, #467, #469 and #470 included).
- [x] 1.2 The placement bar has picture, name, price, materials, ✗, ✓ and a reason that grows upward ("Placement bar on iPhone").
- [x] 1.3 The arrows stay around the ghost, and the map moves when the bar would cover them. Still open: a nudge can take the building off the screen, and a pan can hide it; both are in section 3.
- [x] 1.4 VoiceOver can place and cancel from the bar and nudge with the arrows. Still open: the arrows' labels are English only ("Move ne"); in section 3.

## 2. M2 — PR 2: build tray

Boards: `o2-{p,l,s,x}-choose`, the tray only; the bar below it in those boards is PR 3. New: `BuildTrayView.swift`, `BuildTrayTile.swift`. Changed: `BuildCategory.swift` (`BuildRailModel`), `BuildRailView.swift`, `CityRootView+Build.swift`, `CityUI.swift`, `ResearchPanel.swift`, `SessionBanner.swift`, `TouchPlacementViews.swift` (the hint only).

- [x] 2.1 Compare each MODIFIED requirement this PR touches with the same requirement on `origin/main`, and carry later wording into this change. Verify: a diff of each block shows only the edits this change intends.
- [x] 2.2 Tests-first: translate every scenario of "Build tray on iPhone", "Build tray tile size", "Build tray marks what is missing", "Locked tiles in the build tray", "Build tray stays open", "Closing the build tray", "Tool strip over the build tray", "The build tray leaves room for banners", "iPhone panels slide from the bar", "Build categories, rail and drawers", "Parchment panels" and the scenarios "The coach mark leaves the build controls free" and "Opening the build tray dismisses the coach mark on iPhone" into failing CityUI tests. Verify: they fail for the missing behaviour, not to compile.
- [x] 2.3 Implement to green: the tray's content as pure values: the ordered tiles, where a category starts, the tile width, the missing goods, the price colour, the lock and the VoiceOver text (design D4). Take "Needs %@" from the string table. Verify: the order, size, badge and lock tests pass; `make l10n-check` passes.
- [x] 2.4 Implement to green: `BuildRailModel` keeps the leading tile, and on iPhone a pick leaves the drawer open (design D2). Verify: the "Build tray stays open" tests pass, and the drawer tests for iPad still pass.
- [x] 2.5 Implement to green: `BuildTrayView` in portrait above the dock, and in landscape beside the rail below the top bar. iPhone shows it in place of `BuildDrawerView`; iPad, Mac and Apple TV keep the drawer. Verify: at all four sizes it matches the `choose` boards and cuts off its last tile.
- [x] 2.6 Implement to green: closing the tray drops the tool, except while a placement is pending. A second tap on the highlighted category closes it in this PR (design D3). Verify: the "Closing the build tray" tests pass.
- [x] 2.7 Implement to green: the tool strip only while the guide shows, and banners beside or above the tray (design D3). Verify: with the tray open on the SE in landscape, a town that falls below zero shows the deficit hint and its Resume button works.
- [x] 2.8 Implement to green: the first hint sits above the build controls on iPhone, and opening the tray dismisses it. The text stays. Verify: a fresh install on both phones in portrait shows the hint clear of the build bar.
- [x] 2.9 `design/web`: new `BuildTray` with a preview per state (all buildings, armed, missing goods, locked, landscape), its export and `docs/BuildTray.md`; change `GameScreen` for phones, and `Coachmark` if its place changes. `BuildDrawer` stays for iPad. Verify: `npm run typecheck` and `npm run build` in `design/web` pass.
- [x] 2.10 Refactor under a green bar, and verify `make test-scenarios` is clean for this milestone's requirements.

**Acceptance, in the iOS Simulator**
- [x] 2.11 Count taps from rest in a new game: a house takes 4 (category, House, the map, ✓), the next house 2, another building of the same category 3. Verify: a list of steps in the PR.
- [x] 2.12 At all four sizes in English and German: no label breaks or loses its last letters, and the shortage badge and lock can be read without zooming. Verify: shots in the PR.
- [ ] 2.13 With Reduce Motion on, the tray fades and does not move. With VoiceOver on, a swipe reads every tile with its price, missing goods or tech. Verify: say in the PR what was read.
- [x] 2.14 Pause and resume with a ghost pending from the tray, and turn the phone with the tray open. Verify: the ghost is still there, the tray comes back after ✓, and nothing is off screen.
- [x] 2.15 iPad, Mac and Apple TV show the same drawer, strip, hint and banners as before. Verify: before and after shots of an iPad; the Mac and tvOS schemes build.

## 3. M3 — PR 2b: placing by finger

No new board: nothing changes its look at rest. New: `PlacementDrag.swift`. Changed: `CityRootView+Gestures.swift`, `TouchPlacementViews.swift`, `PlacementBarLayout.swift`, `PlacementBar.swift`, `PlacementBarView.swift`, `PendingPlacement.swift`, `BuildTrayView.swift`.

- [x] 3.1 Repeat 2.1 for "Placement bar on iPhone" and "Palette-armed buildings route through pending placement on iOS". Verify: as in 2.1.
- [x] 3.2 Tests-first: translate every scenario of "Dragging a pending building", "A drag from an arrow pans", "The map follows a nudged building", "Confirming a building out of view shows it first" and "Changing the building while placing" into failing CityUI tests. Verify: they fail for the missing behaviour.
- [x] 3.3 Implement to green: `PlacementDrag`, a value type that decides from the start point whether the drag takes the building and turns the finger's position into a tile. The map's pan gesture asks it at its first reading (design D14). Verify: the drag tests pass at zoom 0.55, 1 and 2.
- [x] 3.4 Implement to green: the map holds still during the drag and clears the bar once the finger lifts. Verify: a drag into the bar's area moves the map only at its end.
- [x] 3.5 Implement to green: a drag from an arrow, or from the ring around it, pans in global coordinates and does not nudge. The arrow hold ends with the pan. Verify: its tests pass, and `ArrowHoldTests` and `ArrowHoldBarTests` still pass.
- [x] 3.6 Implement to green: after a nudge the plot is brought back into view with `PlacementClearance.bringIn`, and the first ✓ on a building out of view shows it. Verify: their tests pass on all four sizes, and VoiceOver's Place confirms at once.
- [x] 3.7 Implement to green: the picture in the bar opens the tray, and a session function changes the kind of a pending placement in one step. The picture's target is at least 44 by 44 points. Verify: the "Changing the building while placing" tests pass and no command is enqueued.
- [x] 3.8 Take the arrows' VoiceOver labels from the string table, in English and German. Verify: `make l10n-check` passes.
- [x] 3.9 `design/web`: the picture in `PlacementBar` becomes a button. Verify: `npm run typecheck` and `npm run build` in `design/web` pass.
- [ ] 3.10 Refactor under a green bar, and verify `make test-scenarios` is clean for this milestone's requirements.

**Acceptance, in the iOS Simulator**
- [x] 3.11 On both phones in both orientations: drag a house five tiles, drag from each arrow, nudge past each edge of the screen, pan the house behind the bar and tap ✓ twice. Verify: a list of what happened in the PR.
- [x] 3.12 A pinch while a building is pending zooms and moves nothing else. Verify: say so in the PR.
- [ ] 3.13 On an iPad and the Mac, dragging, arrows and ✓ work as before. Verify: say so in the PR.

## 4. M4 — PR 3: thumb bar, top row and stocks

Boards: `o2-{p,l,s,x}-rest`, `o2-{p,l,s}-stocks`, `o2-{p,s}-all`, `o2-p-hint`. New: `ThumbBarView.swift`, `PhonePanelSlot.swift`, `StocksShortList.swift`, `PhoneMenuFit.swift`. Changed: `HUDDock.swift`, `StatusPillView.swift`, `HUDViewModel.swift`, `MinimapLayout.swift`, `FirstStepsCardView.swift`, `TouchPlacementViews.swift`, `CityRootView+Build.swift`, `CityRootView+Pause.swift`, `InspectorCallout.swift` (the free area only). Removed: `DateChipView.swift`.

If the PR passes 500 lines, land 4.6 and 4.7 (stocks) as their own PR after the rest.

- [ ] 4.1 Repeat 2.1 against the current `origin/main`. Verify: as in 2.1.
- [ ] 4.2 Tests-first: translate every scenario of "Thumb bar on iPhone", "Category buttons under Done", "Road and Demolish on the thumb bar", "Top row on iPhone", "Menus that do not fit fold into More", "Stocks panel on iPhone", "The stocks panel shows what matters first", "One panel at a time on iPhone", "First steps and orders yield to iPhone panels", "The corner minimap yields on iPhone", "Banners wait while a building is placed", "iPhone HUD target sizes", "Adaptive HUD per idiom", "Status pill and stocks tray", "Swapped thumb bar items ignore early taps", "HUD chrome caps Dynamic Type", "Stocks row layout" and "First-run coach mark for touch placement" into failing CityUI tests. Delete the tests of "Phone date chip". Verify: the new tests fail for the missing behaviour.
- [x] 4.3 Implement to green: `PhonePanelSlot` in the session with the clearing rules (design D1). Verify: the "One panel at a time on iPhone" tests pass without a view.
- [x] 4.4 Implement to green: `ThumbBarView`, resting and building, as a 62 point bar and a 56 point rail. Pause and Speed move here with the pause hotkeys. The bar hides in route mode. Verify: at all four sizes it matches the `rest` and `choose` boards, and Pause and Speed do not move when the tray opens.
- [ ] 4.5 Implement to green: the 44 point top row without controls, the 44 point menu buttons and the fold into More (design D7). Remove the date chip and move the event chip to the left edge under the row. Set the phone's top bar height in `HUDLayout` to 44, which the callout's free area reads. Verify: $999,085 is whole on 375 points; at 667 by 375 with eight menus the row ends with More inside the screen.
- [ ] 4.6 Implement to green: the short stocks list as a pure function (design D5). Verify: its tests pass.
- [ ] 4.7 Implement to green: the stocks panel, All goods and back, and the close button. `-uiTestOpenStocks` opens it. Verify: at all four sizes it matches the `stocks` and `all` boards.
- [ ] 4.8 Implement to green: First steps, order board and corner minimap yield to panels; timed banners wait for a placement. Verify: their tests pass, and the deficit hint still shows while a house is pending.
- [x] 4.9 Implement to green: the first hint's new text, and Build dismisses it. The stored flag keeps its key. Verify: a fresh install shows it once and it matches `o2-p-hint`.
- [ ] 4.10 Add the strings of design D12 marked PR 3 in English and German. Verify: `make l10n-check` passes.
- [ ] 4.11 `design/web`: new `ThumbBar`; change `StatusPill`, `StocksTray`, `FirstStepsCard`, `Coachmark`, `Minimap` if its place changes, and `GameScreen`. Remove `DateChip`, its preview and its doc if nothing uses it. Verify: `npm run typecheck` and `npm run build` in `design/web` pass.
- [ ] 4.12 Refactor under a green bar, and verify `make test-scenarios` is clean for this milestone's requirements.

**Acceptance, in the iOS Simulator**
- [x] 4.13 Count taps from rest: a house 4 (Build, House, the map, ✓), the next 2, a building of another category 4, stocks 1, pause 1. Verify: a list of steps in the PR.
- [ ] 4.14 Measure the share of the screen the HUD covers. At rest it is at most 20% on 402 by 874 and 874 by 402, 26% on 375 by 667 and 28% on 667 by 375. With the tray open it is at most 25%, 32% (SE portrait) and 32% (SE landscape); with the stocks open at most 32% and 42% (SE portrait). Verify: the numbers and how they were measured are in the PR.
- [ ] 4.15 Every control's target is at least 44 by 44 points, 8 points from the next and 4 from the edge at all four sizes, except the arrows. Verify: the layout tests, plus the accessibility inspector on the SE.
- [ ] 4.16 At `accessibility1` and `accessibility5`, no word breaks, More and money stay whole, and the date is hidden but read by VoiceOver. Verify: shots in the PR.
- [ ] 4.17 Rotate with each panel open and with a ghost pending. Verify: the same panel or ghost is there after the turn and nothing is off screen.
- [ ] 4.18 iPad, Mac and Apple TV are unchanged. Verify: before and after shots of an iPad in both orientations; the Mac and tvOS schemes build.

## 5. M5 — PR 4a: pause keeps the town in view

Boards: `o2-{p,l,s,x}-paused`, `o2-p-pausedplace`. New: `PauseStripView.swift`, `GameSession+PausedCommands.swift`, and `World+QueuedCommands.swift` in `Packages/CityCore`. Changed: `CityRootView+Pause.swift`, `PauseMenuView.swift`, `CityUI.swift`, `ThumbBarView.swift`, `World.swift` in `Packages/CityCore`. Closes #412.

- [ ] 5.1 Tests-first: translate every scenario of `simulation-core` / "Input command queue" and "Queued commands apply on request" into failing CityCore tests, and every scenario of "Pausing on iPhone keeps the town in view", "The pause menu opens from the strip" and "Building while paused" into failing CityUI tests. Verify: they fail for the missing behaviour.
- [ ] 5.2 Implement to green: `World.applyQueuedCommands()` and the drain it shares with `tick()` (design D9). Book trades into statistics and goal counters. Verify: the CityCore tests pass, the two worlds of "Applying early gives the same world" encode to the same bytes, and `make test-citycore-framework-free` passes.
- [ ] 5.3 Move the work `step()` does after a tick into a function in the new session file, with no change in behaviour; the autosave hooks stay in `step()`. Verify: all CityUI tests pass before 5.4 starts, and `CityUI.swift` stays under 500 lines.
- [ ] 5.4 Implement to green: `pausesInPlace`, and applying commands at once while paused. Verify: the "Building while paused" tests pass, and with `pausesInPlace` false a command still waits for the tick.
- [ ] 5.5 Implement to green: `isPauseMenuPresented` in the three places of design D8. Verify: tests for the phone and for the iPad cover the sheet, Settings from the menu and `isAnySheetPresented`.
- [ ] 5.6 Implement to green: the strip, the filled Resume button and the "Paused" tag. Verify: at all four sizes they match the boards.
- [ ] 5.7 Add the strings marked PR 4a and the launch flag `-uiTestPaused`, and describe the flag in the `verify` skill. Verify: `make l10n-check` passes.
- [ ] 5.8 `design/web`: new `PauseStrip`; change `ThumbBar`, `PauseMenu` and `GameScreen`. Verify: `npm run typecheck` and `npm run build` in `design/web` pass.
- [ ] 5.9 Refactor under a green bar, and verify `make test-scenarios` is clean for this milestone's requirements.

**Acceptance, in the iOS Simulator**
- [ ] 5.10 Pause, place a house, lay five road tiles, demolish one, sell one wood, wait a minute, then resume. Verify: each change shows at once, the date stands still until the resume, and money matches the prices.
- [ ] 5.11 Pause, open the menu, open Settings, close both. Verify: the game is still paused and the town is visible.
- [ ] 5.12 Save while paused with a new building site and load it. Verify: the site is there and is built after the resume.
- [ ] 5.13 On an iPad and the Mac, pause opens the menu as before and Esc works as before. Verify: say so in the PR with a shot.
- [ ] 5.14 While paused the HUD covers at most 20% on 402 by 874 and 874 by 402, 27% on 375 by 667 and 29% on 667 by 375. Verify: the numbers are in the PR.

## 6. M6 — PR 4b: docked callout and town market

Boards: `o2-{p,s}-house`, `o2-{p,s}-market`. New: `DockedCalloutView.swift`, `PhoneMarketView.swift`. Changed: `InspectorCallout.swift`, `TownMarketUI.swift`, `CityRootView+Gestures.swift`.

- [ ] 6.1 Tests-first: translate every scenario of "Docked callout on iPhone", "The docked callout keeps its building in view", "Town market on iPhone", "The iPhone market starts short", "Inspector callout width", "Inspector callout beside the building", "Road callout keeps off neighbours" and "Town center market panel" into failing CityUI tests. Verify: they fail for the missing behaviour, and the scenarios that did not change still pass.
- [ ] 6.2 Implement to green: `DockedCalloutView` from the callout's existing models, with the three buttons, the 60% limit and the VoiceOver escape (design D10). Verify: it matches `o2-p-house` and `o2-s-house`.
- [ ] 6.3 Implement to green: the map move that keeps the building in view, with Reduce Motion. Verify: its tests pass.
- [ ] 6.4 Implement to green: `PhoneMarketView` with the switch, three or two rows, More goods and Details. Verify: it matches `o2-p-market` and `o2-s-market`, and the disabled rules of "Town center market panel" hold at 1× and 5×.
- [ ] 6.5 Add the strings marked PR 4b. Verify: `make l10n-check` passes.
- [ ] 6.6 `design/web`: change `Inspector`, `MarketPanel` and `GameScreen`. Verify: `npm run typecheck` and `npm run build` in `design/web` pass.
- [ ] 6.7 Refactor under a green bar, and verify `make test-scenarios` is clean for this milestone's requirements.

**Acceptance, in the iOS Simulator**
- [ ] 6.8 In portrait on both phones, select a house at the bottom edge of the map view, a mine, a road, ruins and a rival's building. Verify: the callout does not cover the selected building and every button can be tapped.
- [ ] 6.9 Buy 5 wood and sell 1 in German on the SE. Verify: no label is cut off, and money and stock change by the amounts on the buttons.
- [ ] 6.10 In landscape and on an iPad the callout stands beside the building as before. Verify: before and after shots.
- [ ] 6.11 On 402 by 874 the HUD covers at most 31% with a house selected and 44% with the market open. Verify: the numbers are in the PR.

## 7. M7 — PR 4c: map glide

Boards: `motion-glide`, `motion-glide-rm`. New: `MapGlide.swift`. Changed: `GameSession+Pan.swift`, `GameSession+Minimap.swift`, `CityRootView+Gestures.swift`; in `Packages/CityRender2D`, `IsoWorldScene+Pointer.swift`, `IsoWorldScene+LongPress.swift` and the renderer's sinks.

- [ ] 7.1 Tests-first: translate every scenario of "The map glides after a swipe" and "Only a one-finger pan glides" into failing CityUI tests, and of "A touch stops the glide" into failing CityRender2D and CityUI tests. Verify: they fail for the missing behaviour.
- [ ] 7.2 Implement to green: `MapGlide`, a value type with an injected start time, stepped by `frameWillRender` (design D11). Verify: the distance, cap, slow release and Reduce Motion tests pass.
- [ ] 7.3 Implement to green: start the glide from the pan's end velocity; never after a pinch, a road drag or a Demolish drag. Verify: its tests pass.
- [ ] 7.4 Implement to green: the touch sink, and no tap, paint or long press from the touch that stopped the glide. Verify: its tests pass, and the touch tests of #456 (and #465, once merged) still pass.
- [ ] 7.5 `design/web`: none, because the HUD does not change. Verify: the PR body says so.
- [ ] 7.6 Refactor under a green bar, and verify `make test-scenarios` is clean for this milestone's requirements.

**Acceptance**
- [ ] 7.7 In the iOS Simulator, swipe across a grown town (`-uiTestSeedLived`), stop it with a touch, then swipe against each edge of the map. Verify: a recording in the PR; the stopping touch selects nothing and the edges do not bounce.
- [ ] 7.8 On the Mac, dragging the map with the mouse does not glide. Verify: say so in the PR.
- [ ] 7.9 Swipe on a real iPhone and check that the glide feels neither slippery nor short, and holds the frame rate — DEFERRED (requires an iPhone)

## 8. M8 — Decide about the arrows

- [ ] 8.1 On a real iPhone, place 20 buildings on named tiles by tapping and dragging the outline (section 3), without the arrows. Note how many land on the first try and how many taps each takes — DEFERRED (requires an iPhone)
- [ ] 8.2 Bring the numbers to the canvas and ask for a decision. If the arrows go, propose it as its own change — DEFERRED (requires 8.1)

## Workflow follow-up

- After each merge, republish the changed components to the design system from `design/web`, one at a time, with `npm run ds:build` and the steps in `design/web/scripts/design-system/README.md`.
- After section 7, archive this change. Run 2.1 once more before archiving, because archiving replaces whole requirements.
