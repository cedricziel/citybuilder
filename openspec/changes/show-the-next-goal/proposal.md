## Why

After "First steps" the game sets no goal. In the first hour on 0.3, a newcomer had 30 citizens and did not know what to do next. What merchants need stood only at the bottom of a house's card, and nothing named the research and the buildings behind it. The first merchants moved in without a word.

## What Changes

- When First steps are done, the guide's place shows the next goal: "Merchants", with one row for each good a house still needs, and a tick for each one the town has.
- Every row says how to get the good, and a tap leads to the next thing to do: research, a building, or "Set sail".
- The first house of merchants gets a note card. The goal then becomes the next age, with its citizens and its research.
- Old saves: ticks come from the town itself, so what is long done is ticked at once.

Not in this change: rewards, goals chosen by the player, goals in chapters and in scenarios that have their own.

## Capabilities

### New Capabilities
- (none)

### Modified Capabilities
- `platform-shells`: the goal card after First steps, and the note for the first merchants.

## Impact

- **CityUI:** a new `NextGoal.swift` and `NextGoalCard.swift`, the guide's place in `GameScreen`, the note cards, the More menu, about 30 texts in English and German.
- **CityCore:** nothing, or a read-only query. No saved state.
- **design/web:** `NextGoalCard` (new), `SailingNote`, `GameScreen`.
- **Balance:** none.
- **Size:** three PRs, about 180, 200 and 120 lines, plus tests.
- **Canvas:** [Citybuilder first hour, after 0.3](https://claude.ai/artifact/Gtn59w5ygjNM6EJLrD86SS), section 2, option A, approved by the orchestrator on 2026-12-26.
