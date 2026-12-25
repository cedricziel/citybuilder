## Why

In a newcomer's first hour on a phone (0.2.21), a house stood as a frame for 15 minutes. The player bought planks three times while it stood. It got none, and its card showed an empty bar and no word.

The cause is a rule, not a queue. A new building takes what the island's stores hold at the moment it is placed. After that it never looks at the stores again. Only a producer that ships fresh output over a joined road serves it. A test on the player's own save confirms it: with the stores filled up to 40 planks at the start of each of 8 seasons, houses drew them down to 22 each time and the site still had 0. Without a sawmill on its road, a site cannot be finished at all, whatever the player buys.

The same rule cost the player a $60 fire watch. They bought 2 wood for it several times, and the sawmill used it up before they placed it. They had not dared to confirm at a red "0 of 2".

## What Changes

- **BREAKING (balance):** a waiting building site takes the materials it still needs from the island's stores, each tick, before workshops, exports and houses are served. A bought plank goes to the site first. Of several sites the oldest is served first and completely, by the stores and by producers' carriers.
- The site's card says "Waiting for planks: 0 of 4" and what helps: the good is made here and the next delivery comes here first, or it is not made here, with a button to the market.
- The placement bar says before the tap that the building can start and what it will wait for. The count is amber then. Red stays for what stops the player.

This is also the remedy for goods that vanish (problem 3 of the playtest). A reserve and a pause per workshop were considered and rejected; see design.md, D3.

Not in this change: who used a good (`show-who-uses-a-good`), and placing a building whose material nobody on the island makes. That stays refused with its reason, as today.

## Capabilities

### New Capabilities
- (none)

### Modified Capabilities
- `buildings-and-construction`: waiting sites draw on the island's stores, and come first.
- `platform-shells`: the site's card and the placement bar say what a site waits for.

## Impact

- **CityCore:** one step in `runCarrierSystem` (`World+Carriers.swift`), using the withdrawal of `World+MaterialCost.swift`. No new saved state; in old saves waiting sites start to draw at once.
- **CityUI:** `InspectorView.swift`, `InspectorCalloutParts.swift`, `PlacementBar.swift`, `PlacementBarView.swift`, `MarketVisit.swift`, 5 texts in English and German.
- **design/web:** `Inspector`, `PlacementBar`.
- **Dependencies, build tools:** none.
- **Sizes:** core PR about 150 lines, UI PR about 260 lines, plus tests.
- **Canvas:** [Citybuilder first hour fixes](https://claude.ai/artifact/Qq9F8deEzXtXGaUnfTjLbu), option A for card and bar, approved by the orchestrator on 2026-12-25.
