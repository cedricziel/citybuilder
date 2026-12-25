Each section is one PR of under 500 lines of Swift in `Sources`; tests, texts and `design/web` come on top. Every PR body has `## Design` with the [canvas](https://claude.ai/artifact/KWdnDudTbpdHF3PasJq1KL) and before and after shots, and `## Design system` with the components it changed. Read `design.md` first; "D" numbers point there.

Texts marked **new** are on no board. In the tables, `%lld` and `%@` stand for the placeholders of the catalog. Counted nouns come from the existing `count.*` keys.

## 1. M1 — PR 1: clear cards

Boards: `lines`, `c-card` without its button, `de-card`. Changed: `InspectorView.swift`, `InspectorCallout.swift`, `InspectorCalloutParts.swift`, `InspectorViewModel+Goods.swift`, `InspectorViewModel+Market.swift`, `InspectorSignatureLines.swift`, `InspectorRuinsLines.swift`, `RivalMarketUI.swift`, `CityRootView+Build.swift`, `core.yaml`. Estimate: 250 lines. Merge #646 and #634 first, or rebase on them.

| Building | Goes | Up front | Under Details |
|---|---|---|---|
| Every building | Kind, Anchor, Footprint, Build, State, Road | the problem; fire, ruins, blight and fever lines | nothing |
| Building site | "12/60 ticks" | a progress bar | nothing |
| House | Tier and Needs lines (the tag and the chips say it) | residents, need chips, next tier | stock, market, bonuses, residents' names, time until residents leave |
| Town center, marketplace | nothing more | supplies, porters | nothing (the town center: today's market until PR 2 and 3) |
| Warehouse | nothing more | its supplies and porters, if it is a hub | nothing |
| Lumberjack, forester | nothing more | trees or open grass in reach, recipe | nothing |
| Farms and workshops | nothing more | recipe | nothing |
| Fire watch | nothing more | covers, watchman | nothing |
| Physician | "every 100 ticks" | houses kept safe, herbs | nothing |
| Steam engine, power plant | "Fuelled" | "Out of …", or what it speeds up | nothing |
| Guild hall, monument, gallery, mead hall, forum, temple garden, caravanserai | nothing more | their lines, "Commission art", the export picker | nothing |
| Rival's port | the price sentences | nothing more | market rows without buttons |

| Key | English | German |
|---|---|---|
| `building.townCenter.name` | Town center | Rathaus (as today) |
| `inspector.serves` | Supplies %@, up to %lld road tiles away | Versorgt %@, bis zu %lld Straßenfelder weit |
| `inspector.porters` (as today) | Porters: %lld of %lld out | Träger: %lld von %lld unterwegs |
| `inspector.leavesIn`, **new**, replaces `inspector.shortage` | Residents leave in %@ | Einwohner ziehen fort in %@ |
| `inspector.physician.burns`, **new** wording | Burns %lld %@ every %lld seconds, only while a fever is warned or under way | Verbraucht %lld %@ alle %lld Sekunden, nur solange Fieber droht oder umgeht |
| `a11y.beingBuilt`, **new** | Being built, %lld percent | Im Bau, %lld Prozent |
| `rivalMarket.available`, replaces `rivalMarket.sells` | %lld available | %lld verfügbar |
| `rivalMarket.wants`, replaces `rivalMarket.buys` | wants %lld | sucht %lld |

Delete the keys nothing uses any more: `inspector.kind`, `.anchor`, `.footprint`, `.state`, `.stateName.*`, `.build`, `.buildTicks`, `.ready`, `.road`, `.road.connected`, `.road.none`, `.tier`, `.needs`, `.fuelled`, `.shortage`. Search for each key before you delete it.

- [x] 1.1 Tests-first: turn every scenario of these requirements into a failing test: "A card shows what the player can use", "A building site shows a progress bar", "Inspector callout beside the building", "Rival market in the inspector", "Signature inspector", "The inspector warns of a house about to decline", "Inspector uses culture tier names" and `rendering-2_5d` / "Road-access marker". Add one test that builds every `BuildingKind` in English and German and finds no "tick", "interval", "Intervall", "(x, y)" pair or "operational" in its lines. Verify: they fail for the missing behaviour.
- [x] 1.2 Update the tests that assert the old lines: `InspectorCalloutTests`, `InspectorTextTests`, `InspectorRoadTests`, `InspectorMarketLinesTests`, `ForestryUITests`, `UngroupedNumberTests`, `CountedTextTests`, `DeclineWarningTests`, `FireSeasonPolishTests`, `AgeSignatureUITests`, `CulturePickerTests`, `RivalTownsUITests`, `PackTextTests`. Verify: the PR lists each expectation that changed and why.
- [x] 1.3 Implement to green: `frontLines` and `detailLines`, no lookup by a line's text, and `title == nil` for an empty selection (D1). Verify: a road, a warehouse and a park still show their card with Actions and Demolish.
- [x] 1.4 Implement to green: Details only for houses, ports and, until PR 2 and 3, the town center (D2). A house without Details open is no taller than today.
- [x] 1.5 Implement to green: the missing road as the problem on every card of the player's (D3). Verify: `buildingIssues` is untouched and no new banner appears.
- [x] 1.6 Implement to green: times (D4), the progress bar in the style of the residents' meter, and lines in the normal caption font instead of the monospaced one.
- [x] 1.7 Implement to green: the rival's rows, with the good's icon, name, amount and price.
- [x] 1.8 Change the name in `core.yaml`, run `make gamedata`, and keep the English exception in `spokenName` (D10). The title wraps to two lines at 220 points and has no scale factor. Verify: `make gamedata-check` passes.
- [x] 1.9 Add and delete the texts above. Verify: `make l10n-check` passes.
- [x] 1.10 In the open change `visible-distribution`, bring "Market lines in the inspector" in step: the new wording for the hub, and a house's stock and market under Details. Keep its scenario titles.
- [x] 1.11 `design/web`: in `Inspector`, `lines` holds front lines only and gets normal type; add `progress` (0 to 1) and `details` (lines, shown when open; without it there is no Details button). `RivalMarketPanel` gets rows. Update `docs/Inspector.md`, `docs/RivalMarketPanel.md` and the previews `Inspector`, `GameScreen` and `RivalMarketPanel`, which still show "State: operational". Verify: `npm run typecheck` and `npm run build` in `design/web` pass.
- [x] 1.12 Refactor under a green bar, and verify `make test-scenarios` is clean for this milestone's requirements.

**Acceptance, in the simulator**
- [x] 1.13 iPhone 402 by 874 and 375 by 667, English and German: select a house, a building site, a warehouse without a road, a road, a lumberjack, a fire watch, a physician, ruins and a rival's port. Verify: no line from the "Goes" column, nothing cut off, and Details, Actions and Demolish each take taps in 44 by 44 points.
- [x] 1.14 iPad at 220 points: "Town center" is complete, on one or two lines. Mac and Apple TV: the same cards, and on Apple TV the focus still goes from the card to the top bar and back.
- [x] 1.15 Set the largest text size. Verify: the card keeps the HUD's cap and its footer stays on screen.
- [x] 1.16 Let a house run short of a good. Verify: the time counts down, the buttons don't move, and the line goes when residents start to leave.

## 2. M2 — PR 2: the market sheet on iPhone

Boards: `c-card`, `c-market`, `de-card`, `de-market`, `on-market`, `states`, `se-card`, `se-market`, `se-market-de`, `ax-market`. New: `MarketView.swift`, `MarketRowView.swift`, `MarketVisit.swift`, `MarketSheet.swift`. Changed: `TownMarketUI.swift`, `InspectorCallout.swift`, `CityRootView.swift`, `SessionBanner+Queue.swift`, `GameSession+MapInput.swift`. Estimate: 450 lines; if it grows past 500, tasks 2.6 and 2.7 become their own PR.

| Where | English | German |
|---|---|---|
| Button and title (`market.title`) | Market | Markt |
| Close (`common.done`) | Done | Fertig |
| Wish (`ships.wish.title`) | Your citizens want beer | Deine Bürger wollen Bier |
| Column heads | Buy · Sell | Kauf · Verkauf |
| Stock | You have %lld · You have none | Im Lager: %lld · Keine im Lager |
| Amounts; the group's VoiceOver name | 1 · 5 · Max.; Amount | 1 · 5 · Max.; Menge |
| Buy (`market.buyQuantity`), second line | Buy %lld, $96 | %lld kaufen, $96 |
| Sell (`market.sellQuantity`), second line | Sell %lld, +$24 | %lld verkaufen, +$24 |
| Left, both sides | This season: %lld left to buy, %lld to sell | Diese Jahreszeit: noch %lld zu kaufen, %lld zu verkaufen |
| Left, only sold to the market, **new** | This season: %lld left to sell | Diese Jahreszeit: noch %lld zu verkaufen |
| Left, only bought there, **new** | This season: %lld left to buy | Diese Jahreszeit: noch %lld zu kaufen |
| Grey Buy: sold out | Sold out this season | Diese Jahreszeit ausverkauft |
| Grey Buy: no room | Your stores are full | Deine Lager sind voll |
| Grey Buy: no money | Not enough money | Zu wenig Geld |
| Grey Buy: never sold, **new** | Not sold here | Hier nicht zu kaufen |
| Grey Sell: no stock | None to sell | Nichts zu verkaufen |
| Grey Sell: limit reached, **new** | No more wanted this season | Diese Jahreszeit kein Bedarf mehr |
| Grey Sell: never bought, **new** | Not wanted here | Hier nicht gefragt |
| Market button after the end, **new** | The game is over | Das Spiel ist vorbei |
| Other goods (`market.otherGoods`, `market.hideOtherGoods`) | Other goods (%lld) · Hide other goods | Andere Waren (%lld) · Andere Waren ausblenden |
| Delivery | the `delivery.*` texts of #634, unchanged | unchanged |

VoiceOver reads a row as "Beer, you have none, buy $32, sell $8", as a button that is expanded or collapsed. The dash reads as the "never" text. A grey button reads its reason.

- [x] 2.1 Tests-first: turn every scenario of these requirements into a failing test: "Town center market panel", "Market button on the town center's card", "The market opens on the wanted good", "Opening a good does not trade", "The market remembers the amount", "A trade button says what it does", "A grey trade button says why", "The open market follows the game", "The market sheet on iPhone", "Messages while the market sheet is open" and "What closes the market". Verify: they fail for the missing behaviour.
- [x] 2.2 Implement to green: the section's rows with numbers instead of sentences, the amounts and the reasons (D7). It is a plain model without SwiftUI. Verify: a test buys the button's amount in a `World` and the money changes by exactly the button's price, for each limit in turn: season, money, room.
- [x] 2.3 Implement to green: `MarketVisit` with the order, the open good and the amount per good (D5, D6). Verify: a new opening starts fresh.
- [ ] 2.4 Implement to green: `MarketView` and the sheet, with the delivery row of #634 under its good at full width. Use the pattern of `StatisticsSheetView` and `Parchment`. The header stays, the rows scroll. Verify: it matches the boards at 402 by 874 and 375 by 667 in both languages.
- [x] 2.5 Implement to green: the Market button on the card in the green of `PortButtonStyle`. On iPhone, Details and the old market list go from the town center's card, and `collapsesMarketOnMapTap` no longer applies there. Add the sheet to `isAnySheetPresented`.
- [x] 2.6 Implement to green: messages (D8). `holdsTimedBanners` is true while the sheet is open, except for an urgent banner, which `SessionBannerView` shows as the sheet's bottom inset. Verify: an offer that lapses behind the sheet never shows.
- [ ] 2.7 Implement to green: what closes the market (D8), in one place in the session, before the other card or sheet shows. Verify by hand that a chapter card, the win sheet and the pause menu do appear after the market closed.
- [x] 2.8 Add the texts. Verify: `make l10n-check` passes.
- [x] 2.9 `design/web`: new `MarketSheet` with rows, amounts, Buy, Sell, reasons and the delivery, taken from the canvas; its doc and its preview with the states of `c-market`, `on-market`, `states` and `se-market-de`. `Inspector` gets `market` (icon, title, wish, enabled) for the button. `GameScreen` shows the card with it. `MarketPanel` stays until PR 3, because iPad, Mac and Apple TV still use it. Verify: `npm run typecheck` and `npm run build` in `design/web` pass.
- [x] 2.10 Refactor under a green bar, and verify `make test-scenarios` is clean for this milestone's requirements.

**Acceptance, in the iOS Simulator**
- [ ] 2.11 An island game whose citizens want beer: town center, Market, Buy 3. Verify: three taps, and the money falls by the amount on the button.
- [ ] 2.12 Measure every target at 375 by 667 in German. Verify: none is under 44 by 44 points, and no two overlap.
- [ ] 2.13 Set the largest text size in German, portrait and landscape. Verify: nothing is cut off, Buy and Sell stand one under the other, and Done stays on screen.
- [ ] 2.14 Show each grey reason once. Verify: a shot of each, and the text can be read.
- [ ] 2.15 Keep the sheet open over the start of a new season at 3× speed. Verify: prices, limits and amounts change, no row or button moves, and the chosen amount stays.
- [ ] 2.16 With the sheet open: let a fire break out (`-uiTestSeedFire`), let an order be offered, reach the deficit card, and go bankrupt. Verify: each behaves as in D8's table.
- [ ] 2.17 Paused: pause while the market is open. Verify: today the market closes and the pause menu shows. Once `phone-thumb-bar` section 5 is in, the market can be opened while paused and a trade shows at once, with the date standing still.
- [ ] 2.18 Turn the phone while the market is open. Verify: the open good and the amounts stay.
- [ ] 2.19 With VoiceOver, buy beer from the card. Verify: the order is title, money, Done, heading, rows, and each grey button says its reason.
- [ ] 2.20 iPad, Mac and Apple TV still show today's market under Details. Verify: a shot of each.

## 3. M3 — PR 3: iPad, Mac and Apple TV

Boards: `pad-en`, `pad-de`, `tv-card`, `tv-market`. New: `MarketPanelView.swift`. Changed: `MarketView.swift`, `InspectorCallout.swift`, `InspectorCalloutLayout.swift`, `CityRootView+Build.swift`, `CityRootView+Escape.swift`, `RegularDeliveryRow.swift`. Merge the fix for #637 first; it is a PR of its own. Estimate: 300 lines, and about as many removed. No new texts.

- [ ] 3.1 Rebase on the fix for #637. Its cause: the HUD's left column had a focus section as tall as the screen, drawn over the card. Verify: no focus section of the HUD overlaps the new panel, and the remote reaches the market rows of today's card before any other change.
- [ ] 3.2 Tests-first: turn every scenario of "The market panel on iPad and Mac" and "The market on Apple TV" into a failing test. Rewrite `testTownCenterMarketRowsTakeFocus`; it looks for the old sentences and for "Less". Verify: they fail for the missing behaviour.
- [ ] 3.3 Implement to green: the panel in the card's place at 350 points on iPad and Mac, inside the free area, with a fixed top edge (D9). A free area narrower than 350 points gives it its own width; a narrow iPad window has the iPhone's sheet instead (D9). Verify: it matches `pad-en` and `pad-de`.
- [ ] 3.4 Implement to green: Done, Esc and a map tap. `StepBackState` gets the market, before the inspector's details. Verify: one Esc per step, and a sheet over the panel takes its own Esc.
- [ ] 3.5 Implement to green: Apple TV at the right edge, 820 points wide, focus as in the spec, Back to the card. A row is a button, so it takes the focus even when its good can't be traded. Skip a disabled Buy or Sell. Verify: `testTownCenterMarketRowsTakeFocus` and `testUpFromABuildingCardReachesTheTopBarAndDownComesBack` pass.
- [ ] 3.6 Remove what nothing uses any more: `TownMarketView`, the town center's Details, `collapsesMarketOnMapTap`, `isStacked` of the delivery row if the panel fits it in one row, and the texts `market.buyQuote` and `market.sellQuote`. Verify: `make l10n-check` passes.
- [ ] 3.7 `design/web`: `MarketSheet` gets `variant` (`sheet`, `panel`, `tv`); remove `MarketPanel`, its doc and its preview, and take it out of the design system when you republish. Update `GameScreen`. Verify: `npm run typecheck` and `npm run build` in `design/web` pass.
- [ ] 3.8 Refactor under a green bar, and verify `make test-scenarios` is clean for this change's requirements.

**Acceptance, in the simulators and on the Mac**
- [ ] 3.9 iPad in both orientations and in a 320 point window, English and German: buy, sell, switch the delivery. Verify: every target is at least 44 by 44 points and nothing is cut off, also at the largest text size.
- [ ] 3.10 With the panel open on an iPad: an ordinary message, "Fire!", the deficit card, a new season and the end of the game. Verify: each behaves as in D8's table, and the panel's top edge doesn't move.
- [ ] 3.11 Mac: open, trade and close with the keyboard and the pointer; pause with the market open. Verify: Esc and the pause menu behave as in the spec.
- [ ] 3.12 Apple TV: from the map to "Buy 3", then to the last good and back to the card, with the remote only. Verify: a shot of each step, and the focused element is always visible.
- [ ] 3.13 Apple TV with the end of the game and with the pause menu. Verify: the focus is never lost.
- [ ] 3.14 A play with a real Siri Remote, for speed and feel. — DEFERRED (requires an Apple TV)
