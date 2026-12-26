## Why

Every island can make every good, so ships, routes and rival ports are optional: a player can reach merchants without ever leaving home. `Climate` is stored on every island but gates nothing; `world-terrain` names this change as the follow-up and it was never written. From the 2026-11-14 audit (epic #395); builds on the soil-fertility idea of #261, cut down to what is needed (#400).

## What Changes

**M1, the first slice: merchants need a second island.**

- **Luxury crops belong to a climate.** Hops grow on temperate islands; grapes, tea leaves and coffee cherries on tropical ones. A garden cannot be placed on an island of the other climate.
- **Home and colony islands.** In an archipelago game the home island's climate is the one the player's luxury crop does *not* grow in, and the smallest other island with a town center (the **colony island**) gets the climate it does grow in. Merchants need the luxury, so the top tier needs a second island and a route. Rivals are never seated on the colony island. Everything else can still be made at home.
- **Luxury import.** While the player's luxury crop cannot grow on their home island, the town market sells the culture's luxury good: 12 a season at 200% of its base price. A few merchants are possible without a colony; a growing merchant quarter needs one.
- **Seeing it with existing UI only:** in a game where climate matters, the island caption in the status pill names it, the stocks tray says whether the luxury can grow here, and a placement rejection message names the climate a garden needs. German for every new string.
- **Single-island games and old saves** get a complete profile: every garden grows. They play and look exactly as today.

**Later milestones, each its own decision after M1 has been played:**

- **M2, soil and ore.** A soil yield per crop family (field, grain, pasture) that scales a crop's cycle, ore on some islands only, a forest richness label, and the UI that shows them.
- **M3.** Campaign directives for soil, ore and climate, and a PlayerBot that colonises.
- **M4, design-gated.** Per-tile fertility from #261 and a profile overlay through Claude Design.

## Capabilities

### New Capabilities

None. The profile belongs to `world-terrain`; its effects belong to the capabilities below.

### Modified Capabilities

- `world-terrain`: **BREAKING** (rule change, saves stay compatible) Climate band metadata now drives gameplay and, in archipelago games, follows the player's culture on the home and colony islands; new requirements for the island resource profile, garden climates and the home and colony islands (M1), soil yields, ore and forest richness (M2).
- `goods-and-production`: gardens need their climate (M1); crop cycles scale with soil yield and mines need ore (M2).
- `town-market`: the luxury import line, with its own price.
- `rival-towns`: rivals leave the colony island free.
- `persistence-save-load`: saves without profiles load with the complete profile.
- `platform-shells`: the climate caption, the tray's profile line and the climate rejection message (M1); the soil capsule, the soil inspector line and the ore rejection message (M2).

## Impact

- **CityCore** (framework-free stays true: integer math, no Foundation beyond what is already used): `WorldLayout.swift` (`Island` gains `profile`), new `IslandProfile.swift`, `World+Fixture.swift` (`generate` assigns profiles after `seedTownCenters` and before `seedRivals`), `World+Rivals.swift` (skip the colony island), `Systems.swift` (yield-scaled cycle, M2), `World.swift` and `Terrain.swift` (`PlacementRejection.wrongClimate`, and `.noOre` in M2), `World+Market.swift`, `TownMarket.swift` (import line, effective limits on `MarketQuote`), `WorldSnapshot.swift` (`IslandSummary.climate`, `.profile`).
- **Game data**: a new singleton kind `IslandProfiles` in `packs/core.yaml`; building fields `climate` (the four gardens, M1) and `cropFamily` (farm, grain-farm, sheep-farm, the four gardens, M2). GameDataGen (`Loader.swift`, `Model.swift`, `SwiftEmitter.swift`, `pack.schema.json`) learns both; `make gamedata` regenerates `Generated/`.
- **CityUI**: `StatusPillView.swift`, `HUDViewModel.swift`, `TownMarketUI.swift`, `PlacementRejectionText.swift`, in M2 `GameSession+AreaOfEffect.swift` and an inspector line, `Localizable.xcstrings` (English and German).
- **CityPersistence**: no version bump; `Island` decodes a missing profile as the complete one. A fixture test.
- **Tests**: PlayerBot buys the luxury import when its home cannot grow the luxury. Balance sweeps to rerun are listed in design.md D12.
- No new build-time tools.
- **design/web**: `StatusPill` (its caption is the fixed text "Island") and `StocksTray` (it has no line for the profile) change in the same PR.
- Coordinates with `add-campaigns` (soil and ore directives in M3) and `add-seeded-islands` (PR #440): design D14 fixes the order and the rules both follow.
