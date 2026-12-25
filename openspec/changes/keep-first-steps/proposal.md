## Why

In the first minutes of a newcomer's first hour, the player closed the "First steps" card to see the map. The X removed the guide for the whole session. The player had read one of five steps, and no menu brings the guide back.

The iPhone's card can already fold into a capsule, "First steps 1/5". Only a tap somewhere on the card does it, and nothing says so. When all five steps are met, the guide disappears without a word.

## What Changes

- The card's X becomes an arrow that folds the card into the capsule, on every device. Its target is at least 44 points; it is 36 today.
- The menu that shows and hides the minimap gets "Hide First Steps" and "Show First Steps". Only that hides the guide. The choice is kept on the device until the player shows the guide again.
- When all five steps are met, a banner says so and names what comes next.
- The "Set sail" card uses the same view, so it folds with the same arrow, and the same menu line hides it.

Not in this change: a guided first game (#416) and the card's layout (#616, #618, #670).

## Capabilities

### New Capabilities
- (none)

### Modified Capabilities
- `platform-shells`: "First-hour guide" is replaced by shorter requirements; the guide folds, hides from the menu, comes back, and ends with a banner.

## Impact

- **CityCore:** nothing.
- **CityUI:** `FirstStepsCardView.swift`, `FirstStepsGuide.swift`, `GameSession+SailingSteps.swift`, `CityRootView+Pause.swift`, the `HUDMenu` type, `SessionBanner.swift`, 5 texts in English and German.
- **design/web:** `FirstStepsCard`, `SailingSteps`, `GameScreen`.
- **Dependencies, build tools:** none.
- **Size:** one UI PR of about 200 lines, plus tests. No core PR, no balance checks.
- **Canvas:** [Citybuilder first hour fixes](https://claude.ai/artifact/Qq9F8deEzXtXGaUnfTjLbu), option A, approved by the orchestrator on 2026-12-25.
