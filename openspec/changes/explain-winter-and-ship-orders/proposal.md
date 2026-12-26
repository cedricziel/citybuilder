## Why

Two things in a newcomer's first hour on 0.3 stayed unexplained.

**Winter.** Farms work at half speed in winter and people eat the same. The population jumped between 30 and 13, year after year. The game said "Short of food" and never named winter, or how many people the farms can feed.

**Orders "by ship".** About ten offers from neighbours came, and all of them lapsed. "By ship" did not tell the player that their own ship has to carry the goods, or that a route has to be planned for it. The banners say "Open the board", but the menu calls it "Orders".

## What Changes

- On the first day of autumn, a note card says what the town's farms will feed in winter and how many people live there. It comes only when food won't last, and has a button that opens the build tray at the farm.
- In winter, a house short of food gives winter as the reason, if winter costs more food than was already missing in summer.
- Order texts say "your own ship". An accepted order says where to plan the route, what to load and where to unload it, and says so when no ship is free.
- "The board" goes from every text the player reads.

Not in this change: the winter rule, the size and number of offers, and a route planned from the order itself.

## Capabilities

### New Capabilities
- (none)

### Modified Capabilities
- `goods-and-production`: the world answers whether an island's food lasts the winter.
- `platform-shells`: the winter card, the winter reason, and the words of orders by ship.

## Impact

- **CityCore:** one read-only query. No saved state, no change to the simulation.
- **CityUI:** `GameSession+SailingNotes.swift`, `InspectorView.swift`, `SessionBanner.swift`, `OrdersBoardModel.swift`, `OrdersBoardView.swift`, 12 texts in English and German.
- **design/web:** `SailingNote`, `Inspector`, `OrdersBoard`, `SessionBanner`.
- **Balance:** none.
- **Size:** two PRs, about 90 and 220 lines, plus tests.
- **Canvas:** [Citybuilder first hour, after 0.3](https://claude.ai/artifact/Gtn59w5ygjNM6EJLrD86SS), sections 3 and 4, approved by the orchestrator on 2026-12-26.
