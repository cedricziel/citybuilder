## Why

Ships, ports and routes exist, but no player needs them: every island makes every good, a new game starts on a single island, and a route takes at least 21 taps on an iPhone. After this change a new player wants something from another island, gets it by ship within the first hour, and can say why they sailed. The canvas [Citybuilder: a reason to sail](https://claude.ai/artifact/3QRYCMAC36bYP4JNG254e4) shows the screens. They are approved, with option A for the route; the owner can still overrule that with a comment there.

This change takes over the first milestone of `add-island-specialization` (#439) in a smaller form and moves it ahead of `add-seeded-islands` (#440). `design.md` D2 lists what it keeps, what it drops, and what changes in both.

## What Changes

- **Island games.** A new sandbox game among islands is an *island game*, a flag in the save. Single-island games, scenarios, campaign chapters and old saves are not, and play exactly as today.
- **A start that leads to the sea.** In an island game the town stands near the coast, with a port site at most 10 road tiles away. Seafaring and Cultivation are known, so the first load needs no library, one ship lies at anchor, and the player's second island (the *colony*) has wood and planks for its port and some to spare.
- **A luxury that grows elsewhere.** The merchants' luxury crop grows on the colony and not at home. The town market sells 3 units of the finished luxury a season at twice its price (10 and 24 in later ages). At 3 a season it feeds about one merchant house; the later amounts are what it takes so that no age stays closed to a player who never sails.
- **A house moves up with its first luxury.** In an island game each house that becomes merchants takes one unit. Today one unit in the town center lets every ready house move up at once, and most of them fall back.
- **"Bring hops home."** Tap the port on the other island, then one button. The game picks the ship, the way across the sea and the home port. The port then shows what sails, with one button to stop it, and a second good shares the same ship. The detailed route editor stays, as "Plan a route yourself".
- **"Ships & islands"** replaces the Routes sheet. It lists the islands and the ships, and a tap moves the map there.
- **A house asks once.** Once the town has three houses of citizens, one says that they want beer. Each house of citizens keeps one and pays $2 more tax for it. "Show me" starts four sailing steps, which open the build tray at what is missing; they do not care about the order. "Not now" is final for the banner, and the wish stays in the list.
- **New Game opens on Islands.** "One island" is one tap away. This is the last and smallest PR, and it waits for frame-rate readings on a Mac and a real iPhone.

Not part of this change: undoing a placement (part of #410, its own small PR), settling unclaimed islands, soil and ore, generated maps, new goods, a fourth tier, war and rival ships. The milestone works without all of them.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `world-terrain`: island games, home and colony islands, garden climates, the coastal start and what an island game starts with.
- `sea-transport`: sea paths, what a port can bring home, the `bringHome` command, and how a home route's ship and port behave.
- `town-market`: the luxury import.
- `population-and-needs`: a house moves up with its first luxury, in island games.
- `persistence-save-load`: old saves are not island games.
- `platform-shells`: New Game, the port's callout, "Ships & islands", the house's question, the sailing steps and their banners.

## Impact

- **CityCore** (no new import, integer math only): `World+Fixture.swift`, `World+StartSites.swift`, `World+Placement.swift`, `World+Population.swift`, `World+Market.swift`, `TownMarket.swift`, `World+Supply.swift`, `Systems/ShipTick.swift`, `SeaTransport.swift` (a mark on a route), `Command.swift`, `World.swift` (one flag); new `IslandGame.swift`, `SeaPath.swift` and `World+HomeRoutes.swift`.
- **Game data:** a `climate` for the four gardens and one record of island-game numbers in `packs/core.yaml`. GameDataGen learns both.
- **CityUI:** `NewGameDialogView.swift`, `RouteListView.swift`, `InspectorView.swift`, `PlacementRejectionText.swift`, `BuildTrayTile.swift`; new files for the list, the question and the sailing steps. `CityUI.swift` has 451 of its 500 lines, so new code goes into new files.
- **Saves:** three optional keys: the flag, the mark on a home route, and a record of what the player was told. No version bump.
- **Depends on** the fix for ports whose corner lies over water, which another PR brings: today about half of all valid port sites are refused. Also depends on `phone-thumb-bar` section 4 (PR 3) for the iPhone top row and section 6 (PR 4b) for the docked callout. The boards use that HUD. This change adds the first button to that change's top row, "Top row on iPhone"; the canvas shows it and it is approved.
- **`design/web`:** new `IslandList`, `RouteBanner` and `SailingSteps`; changed `StatusPill`, `Inspector`, `NewGameDialog`, `BuildTray` and `GameScreen`.
- **Issues:** closes #417 except tapping a ship on the map; does the sailing part of #416.
- No new build tools or dependencies.
