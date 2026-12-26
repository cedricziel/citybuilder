## Why

Every single-island game is played on the same 96×96 map, and the archipelago is five hand-placed ellipses on 300×300 whose shapes never change; the seed only moves forest and mountain dots. A second game looks and plays like the first, which hurts replay value (issue #427, epic #398).

## What Changes

**M1, the first slice: every new single-island game is a new island.**

- **A generated single island.** An integer-only generator shapes the island from the seed: a value-noise coast with bays and headlands, smoothed and cleaned, then beach, mountain ranges and forest by noise. It is as big as today's (96×96). macOS and Linux produce byte-equal terrain.
- **Construct, validate, retry.** Every generated world is checked after world generation: the expected island count, a fair start on every island (the existing `StartArea.isFair` rule, no fallback placement), a mine site within 10 road tiles of every town center, a port site near every town center, and one connected sea. A failed attempt retries with the next derived seed, at most 8 attempts; if all 8 fail, the game falls back to the classic map of that layout. Generation always ends, and every start is fair.
- **No new controls.** The New Game dialog opens with a random seed, and a Sandbox single island with a Random or Custom seed gets a generated map. The Default seed still means "same world every time": today's map.
- **Classic maps stay.** Today's two maps become the `classic` map style and keep their generators byte-for-byte. `World.newGame(layout:seed:)` without a map argument still builds them, so scenarios, campaign chapters, UI-test seeds, the title backdrop, the determinism fixture and every existing test keep their maps.
- **Saves.** The world's terrain is already stored in the save, not regenerated, so existing saves load unchanged. A new `map` field records the settings; saves without it decode as Classic. No save version bump.

**M2: generated archipelagos and map options.** The seed also decides island positions and sizes in an archipelago. The dialog gets a **Map size** menu picker (Small, Medium, Large) and, for an archipelago, an **Islands** menu picker (3 to 7). It comes after the first slice of `add-island-specialization` (PR #439), so archipelagos are checked and balanced once, with its home and colony islands in place (design D9).

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `world-terrain`: map style and size join the layout; seeded outlines; validation with bounded retries and the classic fallback (M1); archipelago placement (M2).
- `platform-shells`: New Game opens with a random seed and grows a new island from it (M1); it offers map size and island count (M2).
- `persistence-save-load`: saves before seeded maps decode as Classic.
- `fixed-point-math`: the determinism gate also covers generated maps.

## Impact

- **Code:** `Packages/CityCore/Sources/CityCore/MapSettings.swift` and `SeededIslands/` (new); `World+Fixture.swift` (`newGame` gains `map:`); `World.swift` (new `map`, `mapAttempt` fields); `World+StartSites.swift` (extract the near-mine-site check so the validator reuses it); `DeterminismFixture/main.swift`; `.swiftlint.yml` (float ban covers `SeededIslands/`); `Packages/CityUI/Sources/CityUI/NewGameDialogView.swift`, `NewGameDialogViewModel.swift`; `Localizable.xcstrings`.
- **Not changed:** `IslandGenerator`, `ArchipelagoGenerator`, scenarios, campaign chapters, `UITestSeed`, `TitleBackdrop`, the renderer. The renderer already reads map size from the snapshot; design D10 lists what was checked.
- **Docs:** `README.md` says that Start with untouched options builds `World.newGame()`; the `verify` and `playtest` skills start from the default seed. Both change with M1.
- **Saves:** M1 changes no map size. The Large archipelago of M2 (360×360) stores 44% more terrain than today's 300×300.
- **Balance:** classic-map sweeps must not change at all. Generated maps need their own sweeps before each milestone's release: pacing and solvency on the single island in M1, and all three on the archipelago in M2 (design D12).
- **Design:** no significant visual change. M1 changes a default in the dialog; M2 adds two pickers to an existing dialog section, and `design/web`'s `NewGameDialog` with them. Terrain uses the existing tiles.
