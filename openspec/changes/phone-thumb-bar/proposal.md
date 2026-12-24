## Why

On iPhone the build controls, pause, speed, stocks and menus are spread over both ends of the screen. Every building takes a trip to the bottom, the map and the top, a build drawer closes after each pick, and pausing covers the town with a sheet, so nothing can be planned while time stands still (#412). The canvas [Citybuilder phone HUD](https://claude.ai/artifact/Lrg87gsTCrNn5MZdA8PPAy) compares three answers. Option 2, one thumb bar, is approved; the owner can still overrule it with a comment there.

PR 1 shipped in v0.2.14 (#467, #469). It moved ✗, ✓, price, materials and the refusal reason into a placement bar and kept the arrows around the ghost. This change specifies the PRs after it.

## What Changes

Everything below is for iPhone only. iPad, Mac and Apple TV keep their layouts.

- **PR 2, build tray:** one scrolling tray above the bar holds the buildings of all categories. It stays open between buildings and marks what is missing before the player picks. The first hint no longer covers the build bar.
- **PR 2b, placing by finger:** the player can drag the pending building, pan from an arrow, and change the building while placing it. The map follows a nudged building, and ✓ never builds out of view.
- **PR 3, thumb bar:**
  - Six buttons at the bottom: Build, Road, Demolish, Stocks, Pause and Speed. In landscape they form the left rail.
  - The top row only shows numbers.
  - Stocks open above the bar with the goods that matter first.
  - One panel is open at a time, and banners wait while a building is placed.
  - The date chip goes, because the date is in the top row.
- **PR 4a, pause:** pausing shows a strip above the bar instead of the sheet, and the player can build while paused.
- **PR 4b, callout and market:** in portrait both dock above the bar, with 44-point buttons.
- **PR 4c, map glide:** the map glides on after a swipe and stops at a touch.
- **BREAKING** (`platform-shells`): changes the iPhone parts of "Adaptive HUD per idiom", "Status pill and stocks tray", "Build categories, rail and drawers", "Town center market panel", "Placement bar on iPhone", "HUD chrome caps Dynamic Type", "Inspector callout width", "Inspector callout beside the building", "Road callout keeps off neighbours" and "Parchment panels". Removes "Phone date chip".
- **BREAKING** (`rendering-2_5d`): changes the iPhone parts of "Stocks row layout", "Palette-armed buildings route through pending placement on iOS" and "First-run coach mark for touch placement".
- **BREAKING** (`simulation-core`): "Input command queue" also lets queued commands apply between two ticks.

The arrows stay on iPhone. Removing them is a later decision that waits for a real-phone test, and it needs its own change.

## Capabilities

### New Capabilities
- (none)

### Modified Capabilities
- `platform-shells`: the iPhone HUD: thumb bar, top row, build tray, stocks, pause strip, docked callout and market.
- `rendering-2_5d`: the map glide, the iPhone stocks list and the iPhone first hint.
- `simulation-core`: queued commands can apply while no tick runs.

## Impact

- **CityUI:** new `BuildTrayView`, `ThumbBarView`, `PhonePanelSlot`, `PauseStripView` and `DockedCalloutView`. Changes the views each PR lists in `tasks.md`. `CityUI.swift` is at 451 lines of SwiftLint's 500, so new code goes into new files.
- **CityCore (PR 4a):** one new `World` function that applies the queued commands without a tick. No new import, no change to the save format.
- **CityRender2D (PR 4c):** the scene reports the start of a touch, so a touch can stop the glide.
- **Localisation:** new strings in English and German.
- **`design/web`:** new `BuildTray`, `ThumbBar` and `PauseStrip`; the changed components are listed per PR.
- **Build tools and dependencies:** none.
- **Spec text:** the changed requirements are written on top of `main` at v0.2.14. Each PR starts by comparing them with `main`.
- **Issues:** PR 4a closes #412. PR 1 answered and PR 2 answers the parts of #426 about hard-to-read chips and locked tiles. Undo (#410) and straight roads (#411) are not part of this change.
