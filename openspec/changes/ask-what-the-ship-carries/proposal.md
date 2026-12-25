## Why

A returning player drew a route, put a ship on it, and the ship sailed "Empty". It took about five minutes to find that goods are set by tapping a stop's small label (#702). The label shows a box icon and, once goods are set, a number such as "· 1". The planner's message never mentions goods, and Commit accepts a route without any.

## What Changes

- Each port of the route is a row: its number, its name, a line that says what the ship does there, and a "Goods" button.
- With two ports and no goods, the message asks: "What should the ship carry? Tap Goods."
- Commit refuses a route without goods: "No goods yet: the ship would sail empty."
- The player's ports are named by their island: "Your port on Ashford" instead of "Your port (26, 73)".
- Water stops leave the list. The map shows them, and Undo still takes them back.

Not in this change: the goods sheet that "Goods" opens, the "Ports" menu (#693), the route list, and routes that already exist.

## Capabilities

### New Capabilities
- (none)

### Modified Capabilities
- `platform-shells`: "Route mode" is replaced by shorter requirements, with rows, the question and the refusal.
- `rendering-2_5d`: "Route-authoring input mode" commits only a route with goods.

## Impact

- **CityCore:** nothing. `CreateRoute` still accepts an empty manifest, so old saves and home routes are untouched.
- **CityUI:** `RouteAuthoring.swift`, `RouteAuthoringOverlay.swift`, `RoutePorts.swift` (from #693), a new file for the rows, 11 texts in English and German.
- **design/web:** `RoutePlanner`.
- **Dependencies, build tools:** none.
- **Size:** one UI PR of about 200 lines, plus tests. No balance checks.
- **Order:** build after #693. Archive after `add-reason-to-sail`, whose open PR #684 adds the "Ports" menu to "Route mode"; the text here includes it.
- **Canvas:** [Citybuilder first hour fixes](https://claude.ai/artifact/Qq9F8deEzXtXGaUnfTjLbu), section 5, option A, approved by the orchestrator on 2026-12-25.
