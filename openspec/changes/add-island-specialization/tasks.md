M1 is the first slice and ships alone. M2 to M4 start only after M1 has been played and the owner has decided to go on (design D13). Each milestone implements the parts of the delta specs named in its tasks; the change is archived when the last kept milestone is done, with the specs of dropped ones removed.

## 1. M1 — Data: garden climates and import numbers

- [ ] 1.1 Tests-first: in `Packages/GameDataGen/Tests`, add failing tests that a pack with `kind: IslandProfiles` loads its `luxuryImport`, and that a culture's garden without `climate` and any other building with `climate` are rejected by the validator. Confirm red.
- [ ] 1.2 Implement to green: GameDataGen. Extend `pack.schema.json` (kind enum, `IslandProfiles` `if/then` block, building field `climate: temperate|tropical`), `Loader.swift`, `Model.swift`, `Validator.swift` and `SwiftEmitter.swift`, following the `Logistics` singleton. Emit `Generated/IslandProfiles+Generated.swift` (`enum IslandProfilesCatalog`) and `BuildingKind.cropClimate: Climate?`.
- [ ] 1.3 Add the data (design D2): the `IslandProfiles` item with `luxuryImport` in `packs/core.yaml`; `climate` on hop-garden (temperate), vineyard, tea-garden, coffee-grove (tropical). Run `make gamedata` and commit the regenerated files with the packs. `make gamedata-check` must be clean.

## 2. M1 — Simulation: climates, placement and rival seats

- [ ] 2.1 Tests-first: in `Packages/CityCore/Tests/CityCoreTests/IslandProfileTests.swift`, translate into `@Test("scenario: …")` tests with the scenario titles lowercased: `world-terrain` / Climate band metadata, Island resource profile (in M1 the profile holds the garden rule only), Garden climates, Home and colony islands; `goods-and-production` / Gardens need their climate; all of `rival-towns`. Seed loops use `sweepSeeds(0 ..< 50)` where the scenario says 0 to 49. Confirm red.
- [ ] 2.2 Implement to green: `IslandProfile.swift` (D1) with `everyGarden` and `complete`; `Island.profile` with `decodeIfPresent ?? .complete`; `World.soilYield(of:on:)`, which in M1 answers for gardens only.
- [ ] 2.3 Implement to green: `World.assignIslandProfiles()` (D3 steps 1 and 2) in a new `World+IslandProfiles.swift`, called in `World.generate` after `world.culture = culture` and before `seedRivals`; `World.colonyIslandID`; `World.importsLuxury` (D6 condition).
- [ ] 2.4 Implement to green: `PlacementRejection.wrongClimate(BuildingKind)` in `Terrain.swift` with code `wrong_climate`, checked in `World.canPlace` between `siteRejection` and `materialRejection`, not inside `siteRejection` (D5).
- [ ] 2.5 Implement to green: `seedRivals` skips the colony island (D7).
- [ ] 2.6 Update every test that compares encoded saves or snapshots byte for byte and changes only because `Island` gained `profile`; name them in the commit body.
- [ ] 2.7 Refactor under a green bar: `xcrun swift test --package-path Packages/CityCore --filter IslandProfile`, then the `WorldLayout`, `FairStartSite`, `StarterMineSite` and `RivalTowns` suites. `StarterMineSiteTests` and `FairStartSiteTests` must pass without edits.

## 3. M1 — Market import and PlayerBot

- [ ] 3.1 Tests-first: translate every scenario of `specs/town-market/spec.md` into tests in `Packages/CityCore/Tests/CityCoreTests/LuxuryImportTests.swift`. Confirm red.
- [ ] 3.2 Implement to green: world-level `marketTerms(for:)` and `marketPrice(_:_:)` in `World+Market.swift` (D6), used by `marketQuotes`, `marketLeft` and `applyMarketTrade`; `MarketLedger.left` takes the limit; `MarketQuote` gains `buyLimit` and `sellLimit` from those terms. Rivals keep the pack terms. The existing "No trade loop makes money" test must stay green and cover the import.
- [ ] 3.3 Implement to green: snapshot fields `IslandSummary.climate`, `IslandSummary.profile`, `WorldSnapshot.importsLuxury` (D9), with a test that a new archipelago snapshot carries the home island's profile.
- [ ] 3.4 PlayerBot (D11) in `Tests/CityCoreTests/PlayerBot+MidGame.swift`: drop the luxury garden and producer steps when `importsLuxury`; with `tradesAtMarket`, buy `min(8, marketLeft(luxury, .bought))` when the island holds fewer than 6 of the luxury. Add a test that a market-arm bot on archipelago seed 0 owns at least one merchant house by year 10.
- [ ] 3.5 Refactor under a green bar.

## 4. M1 — Saves

- [ ] 4.1 Tests-first: translate every scenario of `specs/persistence-save-load/spec.md` into tests in `Packages/CityPersistence/Tests/CityPersistenceTests/IslandProfileMigrationTests.swift`, using `Fixtures/saves/v12_houses_before_porters.json` for the version-12 fixture and a hand-edited copy with a hop garden on a tropical island for the second scenario (`Fixtures/saves/v12_hop_garden_tropical.json`). "A profile without soil and ore loads the complete values" waits for M2. Confirm red.
- [ ] 4.2 Implement to green: no version bump; the `Island` decoder default from 2.2 makes them pass. Fix whatever else the fixtures expose.

## 5. M1 — UI text on existing surfaces

- [ ] 5.1 Tests-first: in `Packages/CityUI/Tests/CityUITests/IslandProfileTextTests.swift`, translate the scenarios of `platform-shells` / Island climate in the status pill, Hop garden climate message, Tray line on a single island and Equal profiles in different climates read differently. In M1 the tray line on a tropical home reads "Hops: can't grow". In `TownMarketUITests.swift`, both scenarios of Market panel offers the luxury import: a luxury with a pack limit of 0 shows Buy when its limit in force is 12. Confirm red.
- [ ] 5.2 Add the M1 keys of design D8 to `Packages/CityUI/Sources/CityUI/Resources/Localizable.xcstrings` with English and German marked `translated`, each with a comment. `make l10n-check` must pass.
- [ ] 5.3 Implement to green: the pill caption (`StatusPillView.islandButton` reads a caption from `HUDViewModel.currentIslandCaption`, which is `hud.island` when no summary is shown or every garden grows there).
- [ ] 5.4 Implement to green: the tray line (`IslandProfileText.line(island: IslandSummary, culture:)` in a new `IslandProfileText.swift`, since the climate is not part of the profile; nil when every garden grows; one `Text` under the header in `StocksTrayView`, `.caption2`, `.secondary`).
- [ ] 5.5 Implement to green: `TownMarketSection` takes buyable, sellable and traded-this-season from the quote's `buyLimit` and `sellLimit` (D6).
- [ ] 5.6 Implement to green: the `PlacementRejectionText` case for `.wrongClimate(kind)`: building name via `SessionBanner.sentenceCase(kind)`, climate via `climate.needs.*` from `kind.cropClimate`. The banner and the tile menu both get it through `message(for:)`, with no change at their call sites.
- [ ] 5.7 Update `design/web` in the same PR: `StatusPill` takes its island caption as a prop (it is the fixed text "Island" today), `StocksTray` takes an optional profile line, both with their previews. `MarketPanel` already takes its rows as props. Name them under `## Design system` in the PR. `npm run typecheck` and `npm run build` in `design/web` stay green.
- [ ] 5.8 Refactor under a green bar.

## 6. M1 — Verify and sweeps

- [ ] 6.1 `make lint`, `make gamedata-check`, `make l10n-check` and `make test-scenarios` clean for the scenarios of this milestone.
- [ ] 6.2 Smoke the sweeps with `SWEEP_SEEDS=1 scripts/sweeps/run-release-sweeps.sh` (no slot needed).
- [ ] 6.3 With the sweep slot from the orchestrator: run `solvency`, `pacing` and `rivals` on the merge base and on the branch, and compare by the table in design D12. Put the comparison in the PR body.
- [ ] 6.4 In-game check of the pill caption, tray line, market row and climate rejection on a small iPhone and an iPad, in English and German (needs the simulator slot).
- [ ] 6.5 One `playtester-trader` session on an archipelago, with the simulator slot: does the player find out why merchants need the colony, buy the import without it becoming a chore, and get a luxury route running? Nothing else tests the colony before M3. Report the answers to the owner with the M2 decision.

## 7. M2 — Soil, ore and forest richness

- [ ] 7.1 Owner decision after 6.5: go on, change or drop M2.
- [ ] 7.2 Tests-first: GameDataGen tests for `climates`, `soilSteps`, `yieldRange`, `oreChancePercent`, `forest` and the building field `cropFamily`; the remaining scenarios of `world-terrain` (Soil yields, Ore and forest richness, and the soil and ore parts of Island resource profile), `goods-and-production` (Soil yield scales crop cycles, Mines need ore), `persistence-save-load` ("A profile without soil and ore loads the complete values") and `platform-shells` (the full tray line, soil capsule, inspector line, no-ore message). Confirm red.
- [ ] 7.3 Implement to green: the remaining data (D2) with `make gamedata`; `CropFamily`, `ForestRichness` and the other `IslandProfile` fields, each decoded with its complete value as the default (D1); steps 3 to 5 of `assignIslandProfiles()` with the SplitMix hash over `(seed, islandID, salt)`, salts 1 grain, 2 pasture, 3 ore.
- [ ] 7.4 Implement to green: `World.cropCycle(_:yield:)` and the yield-scaled cycle in `Systems.swift` `runProductionSystem` (D4), fetching `tileToIslandMap()` once per pass only when a crop producer is operational.
- [ ] 7.5 Implement to green: `.noOre` (code `no_ore`) in `World.canPlace`, not in `siteRejection` (D5); no mine sites in the area highlight on an island without ore. `StarterMineSiteTests` must pass without edits.
- [ ] 7.6 Implement to green: the M2 strings; the full tray line; the soil capsule (`GameSession.areaCountCapsule` gets a branch for kinds with a `cropFamily`, text `aoe.soil`, tone neutral ≥ 100, `.low` below); the inspector line `inspector.soil`; `PlacementRejectionText` for `.noOre`; the `design/web` counterparts (`AreaCountCapsule`, `Inspector`, `StocksTray`).
- [ ] 7.7 Refactor under a green bar, then the checks of 6.1 and the sweeps of 6.3 against this milestone's merge base.

## 8. M3 — Campaign directives and a colonising PlayerBot

- [ ] 8.1 Tests-first: scenarios for `TerrainDirective.soil(IslandRef, CropFamily, Int)`, `.noOre(IslandRef)` and `.climate(IslandRef, Climate)`, applied after profile assignment, in a new delta of `campaigns`. Confirm red.
- [ ] 8.2 Implement to green: the three directives in `World+TerrainDirectives.swift`, their pack fields for chapters, and `make gamedata`.
- [ ] 8.3 PlayerBot colonises: a port on the colony, the luxury garden and producer there, a route home. Rerun `pacing`; archipelago `heldShare` must return to within 0.10 of the pre-change baseline.
- [ ] 8.4 Refactor under a green bar.
- [ ] 8.5 Verify make test-scenarios clean for this milestone's capabilities.

## 9. M4 — Per-tile soil and the profile overlay (design-gated)

- [ ] 9.1 Claude Design canvas: the island profile overlay, the per-tile soil tint (#261, on the #241 canvas) and a profile preview in the New Game dialog, with today's screens as the "before", 2–3 options and a recommendation; owner's go-ahead before code.
- [ ] 9.2 Tests-first: per-tile fertility scenarios (70–130% under a field's footprint, every start area holding a block at 100% or more for food and grain). Confirm red.
- [ ] 9.3 Implement to green: per-tile soil and the approved overlay; `design/web` counterparts.
- [ ] 9.4 Refactor under a green bar.
- [ ] 9.5 Verify make test-scenarios clean for this milestone's capabilities.
