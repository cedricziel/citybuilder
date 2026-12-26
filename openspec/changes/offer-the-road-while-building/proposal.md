## Why

In a newcomer's first hour on 0.3 (iPhone, 375 × 667 points), nearly every new building stood without a road. A farm was idle for about 14 minutes while the town went hungry, and a fire watch for about 7. The player saw the red icons and did not connect them to the missing food.

"Show me" solved each case at once. But it is offered only on an opened card, and nothing says a word about roads before or right after placing. The banner that names a problem speaks once per session, for the first building only.

## What Changes

- **Before the check mark:** the placement bar says "No road here yet. It won't work without one." The line goes as soon as the building stands beside a joined road. The check mark stays on.
- **After the check mark:** on the iPhone layout, the "Show me" view opens by itself with the missing tiles and their price. Its cross closes it, and it is not offered again until the build tray is closed.
- **If a building is left without a road for a season:** a note card with "Show me" names it, a farm first. It replaces today's banner for road problems.
- The first step "Build a farm" counts only a farm with a road.
- iPad, Mac and Apple TV get the line in the tool strip. The view does not open by itself there, because one click places the next building at once.

Not in this change: the road search itself, building the road together with the building (option C), and problems other than roads.

## Depends on

- The fix to the road search that goes into 0.3: a port without a road is always a goal (design.md, D1). Without it, this change would offer a long wrong way unasked.
- #754: a forester needs no road, so it must not be reported.

## Capabilities

### New Capabilities
- (none)

### Modified Capabilities
- `platform-shells`: the placement bar and the tool strip name a missing road, the gap view opens after placing, and a note card replaces the banner for road problems.

## Impact

- **CityCore:** one read-only query for a building not yet placed. No saved state, no change to the simulation.
- **CityUI:** `PlacementBar.swift`, `PlacementBarView.swift`, `PendingPlacement.swift`, `RoadGapView.swift`, `ToolStrip` views, `GameSession+SailingNotes.swift`, `SessionBanner.swift`, `FirstStepsGuide.swift`, 7 texts in English and German.
- **design/web:** `PlacementBar`, `ToolStrip`, `SailingNote`.
- **Balance:** none. The farm step changes only the guide.
- **Size:** two PRs, about 80 and 250 lines, plus tests.
- **Canvas:** [Citybuilder first hour, after 0.3](https://claude.ai/artifact/Gtn59w5ygjNM6EJLrD86SS), section 1, option B, approved by the orchestrator on 2026-12-26.
