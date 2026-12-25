## Why

In a newcomer's first hour on a phone, 92 planks were gone six minutes later. The player guessed that houses had used them and wrote "nothing told me how fast". Stocks shows a count and nothing else. A second time, 90 wood piled up and the planks were gone, and again Stocks said only that.

The game already books every season what was made, bought and sold, and what houses, workshops and building sites used. The Statistics sheet adds the three uses up to one number, and it sits two taps away in a menu.

## What Changes

- On iPhone, every good in the Stocks panel is a button. It opens the good's own page in the same panel: what came in and who used it, for this season and the last one.
- When building sites wait for the good, the page says how many and for how much.
- A back button returns to the list.

Who gets a scarce good first is decided in `building-sites-come-first`, not here. No reserve and no pause are added.

Not in this change: warnings before a good runs out (#295), rates in the list (#415), the same page in the tray of iPad and Mac, and figures per island.

## Capabilities

### New Capabilities
- (none)

### Modified Capabilities
- `platform-shells`: a good's page in the iPhone's Stocks panel.

## Impact

- **CityCore:** nothing. The snapshot already carries `StatisticsHistory`.
- **CityUI:** `StocksPanelView.swift`, a new `StocksGoodPage.swift`, `PhonePanelSlot.swift`, 11 texts in English and German.
- **design/web:** `StocksPanel`.
- **Dependencies, build tools:** none.
- **Size:** one UI PR of about 230 lines, plus tests. No core PR, no balance checks.
- **Canvas:** [Citybuilder first hour fixes](https://claude.ai/artifact/Qq9F8deEzXtXGaUnfTjLbu), option A, approved by the orchestrator on 2026-12-25.
