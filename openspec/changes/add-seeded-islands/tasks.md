Every test is written first and seen to fail. Test names are `@Test("scenario: <scenario title>")` for each scenario in this change's specs. Run CityCore tests with `xcrun swift test --package-path Packages/CityCore --filter <Suite>`, never bare `swift`. "Design Dn" refers to `design.md`. M1 (sections 1 to 7) is the first slice and ships alone; M2 (section 8) starts after the first slice of `add-island-specialization` is on `main` (design D9).

## 1. M1 — Pin the classic maps before touching anything

- [ ] 1.1 On a fresh branch from `main`, add `Packages/CityCore/Tests/CityCoreTests/MapHashSupport.swift` with `terrainHash(_ grid: [TerrainType]) -> UInt64`: FNV-1a 64 (offset `0xcbf29ce484222325`, prime `0x100000001b3`) over the UTF-8 bytes of the raw values joined with `\n`.
- [ ] 1.2 Add `ClassicMapPinTests.swift`: record the terrain hash and the islands' ids, tile counts and bounds (not climates, which `add-island-specialization` changes) of `World.newGame()`, `World.newGame(layout: .archipelago, seed: 0)` and `World.newGame(layout: .archipelago, seed: 0xC17B)` on `main` as constants. Scenarios "A new game without map settings is classic" and "The classic island list is unchanged". Commit this before any production change, so it is green on `main`.

## 2. M1 — Map settings

- [ ] 2.1 Test first: "Map settings persist across save/load", in M1 with a generated Medium single island.
- [ ] 2.2 Add `Packages/CityCore/Sources/CityCore/MapSettings.swift` with `MapStyle`, `MapSize` and `MapSettings` as in design D1, and `side(for:)` per the D2 table. The type is complete from the start, so M2 changes no saved field.
- [ ] 2.3 In `World.swift`, add `map: MapSettings` (default `.classic`) and `mapAttempt: Int?`, decoded with `decodeIfPresent` following the file's existing pattern for new fields. Don't bump `SaveFile.currentVersion`.
- [ ] 2.4 Add `map: MapSettings = .classic` as the last parameter of `World.newGame(layout:seed:…)`. The classic branch stays exactly as it is today and sets `world.map = .classic`. Add no profile hook (design D9).

## 3. M1 — Single-island generator

- [ ] 3.1 Tests first in `SeededMapGeneratorTests.swift`, on single islands: "Different seeds give different outlines", "Outlines are not ellipses", "Generated islands have no lakes and no islets", "Shares are counted", "Mountains stay inland" and "Single-island layout deterministic per seed" (update it to pass map settings). Scenario tests that inspect generator terrain call `SeededMapGenerator.terrain(…)` directly. Add `SeededMapGenerator.blueprints(…)` as `internal` for the ellipse test.
- [ ] 3.2 `Packages/CityCore/Sources/CityCore/SeededIslands/MapHash.swift` and `ValueNoise.swift` (design D3), with unit tests for known lattice values and that `fbm` stays in 0…4095.
- [ ] 3.3 `SeededIslands/IslandShaper.swift`: raw mask, two majority passes, spurs and notches, largest component, lake fill, minimum size, land-only stamping (design D4); then beach, mountain and forest by count (design D6). Return nil on a failed minimum size.
- [ ] 3.4 `SeededIslands/SeededMapGenerator.swift`: `static func terrain(layout:map:seed:attempt:) -> (grid: [TerrainType], width: Int, height: Int)?` with the single-island blueprint (design D5) and `attemptSeed` as in design D3. It returns nil for an archipelago until M2.
- [ ] 3.5 Extend the `tick_float_ban` rule's `included` in `.swiftlint.yml` to `Packages/CityCore/Sources/CityCore/(Systems|SeededIslands)/.*\.swift`. Run `make lint`.
- [ ] 3.6 Measure worst-case and mean `World.newGame` time for the Medium single island: seeds 0 ..< 200 in release on the dev Mac, and the slowest of those seeds on the oldest iPhone at hand. Put the numbers in the PR. Over 1.5 s on the phone → do 6.4.

## 4. M1 — Validation, retry and fallback

- [ ] 4.1 Tests first in `MapValidatorTests.swift`: "The validator catches an unfair start", "The validator catches a split sea", "The validator catches a missing port site", "A failing attempt retries with the next one", "Eight failing attempts fall back to the classic map". Also a unit test that a town center owned by a rival passes the mine and port checks on hand-made terrain. For the retry tests, give `World.newGame`'s generated path an internal seam: a `terrain` closure parameter on an internal overload, defaulting to `SeededMapGenerator.terrain`.
- [ ] 4.2 Extract `World.hasNearMineSite(besideTownCenterAt:island:tileToIsland:)` from the early-return guard of `raiseStarterMineSite` in `World+StartSites.swift`, and make `raiseStarterMineSite` call it. A pure refactor: `StarterMineSiteTests` and `ClassicMapPinTests` stay green unchanged.
- [ ] 4.3 `SeededIslands/MapValidator.swift` with `MapCheckFailure` and `failures(in:)`, checks 1 to 7 of design D7. Checks 4 to 6 run on one probe copy with every `Tech` marked researched and `rivals` empty, so `siteRejection(…, for: .player)` answers for the ground on every island. Port check: scan anchors on the town center's island in row-major order and stop at the first with `siteRejection(.port, …) == nil` within Chebyshev 40.
- [ ] 4.4 The generated branch of `World.newGame`: 8 attempts, validate, then the classic fallback, recording `map` and `mapAttempt` (design D7). Seasonal events and other `newGame` options apply to the returned world exactly as on the classic path.
- [ ] 4.5 `MapSettingsPersistenceTests.swift`: "Old save loads as classic" and "Loading does not regenerate a generated map" (with a generated single island in M1).
- [ ] 4.6 Check by hand once, then note it in the PR: build a generated save on this branch, check out `main`, and load it with `SaveStore`. It must load, because the unknown `map` key is ignored and terrain is stored (design, Migration Plan).

## 5. M1 — Property tests, determinism and rendering

- [ ] 5.1 `GeneratedFairStartPropertyTests.swift`: "Generated maps keep fair starts across 200 seeds" (`.serialized`, `arguments: Array(UInt64(0) ..< 200)`), single island Medium. It asserts each condition directly: `startArea(…).isFair`, `hasNearMineSite`, a port anchor scan, a water flood fill. It does not call `MapValidator`. Each world must also have `map.style == .generated` and a non-nil `mapAttempt`, since a classic fallback would pass the rest. Print one `MAPGEN_SWEEP` line per world (design D12). If the debug run takes over 120 s, apply the D13 split and say so in the PR.
- [ ] 5.2 "Generated terrain is pinned": record the single island's golden hash after the first green run.
- [ ] 5.3 `Packages/CityRender2D/Tests`: for 20 generated single islands, every non-nil `TerrainTransitionMap.transition(at:)`'s `assetName` and seasonal variants exist in the bundled atlas, the same way the existing atlas tests look names up.
- [ ] 5.4 `DeterminismFixture/main.swift`: add `generated` to `Fixture` (design D13) and tick it like the others. Test "Determinism gate covers map generation": a CityCore test that builds the same world the fixture does and asserts it records a generated style and a non-nil attempt. The macOS and Linux CI jobs do the byte comparison.

## 6. M1 — New Game dialog

- [ ] 6.1 Tests first in `Packages/CityUI/Tests/CityUITests/NewGameDialogTests.swift`: "A random seed starts on a new island", "The Default seed starts the classic map", "Scenarios stay on the classic map", "A failed generation still starts a game" (through the seam of 4.1), "The dialog opens with a random seed", "UI tests keep the classic map". Until M2 a random archipelago commits the classic map. Update the dialog tests that assumed the Default seed on open or after cancel, such as "Default values produce the MVP world", to pick Default.
- [ ] 6.2 `NewGameDialogViewModel`: `mapSettings` per the table in design D8; the random seed in `init` (when no `seedMode` is passed) and in `cancel()`, or Default when a `-uiTest…` flag is present; sandbox `commit()` passes `map:`. No view change and no new string.
- [ ] 6.3 Docs and design: the last paragraph of "Title screen and New Game" in `README.md`; the launch steps in `.claude/skills/verify/SKILL.md` and `.claude/skills/playtest/SKILL.md` (pick Default when a known map is wanted); `design/web`'s `NewGameDialog` opens on Random, with its preview. `npm run typecheck` and `npm run build` in `design/web` stay green.
- [ ] 6.4 Only if 3.6 measured over 1.5 s on the phone: move `commit()`'s work off the main actor, keeping the Start button disabled while it runs (no new UI). Add a test that Start stays disabled until the world is ready.

## 7. M1 — Balance and wrap up

- [ ] 7.1 Add `MAP_STYLE=generated` to `PlayerBotTestSupport.swift`: when set, single-island sweep worlds use `.generated(size: .medium, islandCount: 1)`.
- [ ] 7.2 Run the touched suites (`ClassicMapPinTests`, `SeededMapGeneratorTests`, `MapValidatorTests`, `GeneratedFairStartPropertyTests`, `FairStartSiteTests`, `StarterMineSiteTests`, `WorldLayoutTests`, `IslandNameTests`, `TerrainDirectiveTests`, CityUI `NewGameDialogTests`), `make lint`, `make l10n-check`, and `openspec validate add-seeded-islands --strict`.
- [ ] 7.3 With the sweep slot from the orchestrator: the classic release sweeps (`scripts/sweeps/run-release-sweeps.sh`) on the merge base and on the branch, whose lines must be byte-identical; then `pacing` and `solvency` on generated single islands, compared with the classic ones by the regression rules in design D12. The generated single island doesn't ship before this passes. If a rule fails, tune only the design D6 shares or the D4 coast constants, rerun 5.1 and 5.2 (update the golden hash with a reason), then this task.
- [ ] 7.4 One `playtester-newcomer` session on a small iPhone with the default options, with the simulator slot: the new island reads well, and the first steps work on it.
- [ ] 7.5 PR against `main`: `## Design` "none: no significant visual change; the dialog opens on another seed mode"; `## Design system` names `NewGameDialog`. Include the 3.6 numbers and the `MAPGEN_SWEEP` summary (attempt histogram, minimum grass, minimum trees, maximum mine steps). `Refs #427`. Update `scripts/sweeps/README.md` with `MAP_STYLE` and the generated baseline.

## 8. M2 — Archipelagos and map options

- [ ] 8.1 Tests first: "Generated map sides follow the size", "Archipelago layout deterministic per seed", "The home island covers the map's centre", "Island count follows the settings", "The sea is one body", "Islands keep a channel between them", "Generated islands carry a climate", "Rival islands pass the checks", "Fewer islands seat fewer rivals", "Generated starts do not depend on difficulty", and the archipelago halves of the M1 tests, the persistence tests included. Also: every island of a generated archipelago has a profile, home can't grow the player's luxury and the colony can (design D9).
- [ ] 8.2 `SeededIslands/ArchipelagoPlanner.swift`: the archipelago placement with the radius table, 200 tries per island and the RNG draw order (design D5). Return nil when an island can't be placed. Test that a stamp never erases land of an island whose box it overlaps.
- [ ] 8.3 Property tests: 200 seeds of the Medium archipelago with 5 islands, and "Every size and island count passes" (seeds 0 ..< 20 × 3 sizes × {single island, 3, 4, 5, 6, 7}), with every assertion of 5.1, the style and attempt included. The second golden hash; `generatedArchipelago` in `DeterminismFixture`; 5.3 for archipelagos.
- [ ] 8.4 The Map size and Islands pickers (design D8): tests "Map choice reaches the world", "Pickers show only where they matter" and "Map labels are translated"; `mapSize`, `islandCount` and the two `showsPicker` properties in the view model; `layoutSection`; the five keys with `de` marked `translated`; `make l10n-check`; `design/web`'s `NewGameDialog` with both pickers.
- [ ] 8.5 Measure `World.newGame` as in 3.6 for the Medium and Large archipelago with 5 and 7 islands, and `GroundMacroField` build time and memory for the Large archipelago (design D10). Do 6.4 if it is now needed.
- [ ] 8.6 `MAP_STYLE=generated` also covers the archipelago (`.generated(size: .medium, islandCount: 5)`). With the sweep slot, run the classic sweeps on the merge base and the branch (byte-identical), then `pacing`, `solvency` and `rivals` on generated archipelagos, compared by the rules in design D12. If a rule fails, tune only the D6 shares, the D4 coast constants or the D5 radius table, and rerun 8.3.

## 9. M3 — Follow-ups (separate changes)

- [ ] 9.1 Chapter packs and scenarios may name map settings (`map:` in the chapter data, `ChapterEmitter`, `Validator+Chapters`). Terrain directives must be retuned per chapter, so this is its own change.
- [ ] 9.2 Optional: show the player when a generated request fell back to the classic map.
