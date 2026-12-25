## Why

The town center's market sits under Details, below seven lines of text. Every good is a two-line sentence with up to four word buttons about 16 points high, one wrong tap trades at once, and the good the citizens ask for comes seventh. The other cards have the same trouble in small: "Anchor: (40, 61)", "Build: ready" and "State: operational" fill them without telling the player anything.

The canvas [Citybuilder: the building card and the market](https://claude.ai/artifact/KWdnDudTbpdHF3PasJq1KL) shows the current state and three options. **Option C is chosen** (25 December 2026). A comment from the owner on the canvas overrides it.

## What Changes

Three PRs, one after the other:

1. **Clear cards.** Lines that only say that nothing is wrong go from every building's card. What is left is up front, in plain words. Only houses and ports keep a Details button. "Town Ctr." becomes "Town center".
2. **The market sheet on iPhone.** The town center's card gets a Market button. It opens a parchment sheet: one row per good, the wanted good first and open, one amount switch, and one Buy and one Sell button that name amount and price, or say why they are grey. The delivery switch from #634 moves into the sheet.
3. **iPad, Mac and Apple TV.** The same market as a panel in the card's place, which the Apple TV remote reaches in full. The fix for #637 comes first, in a PR of its own.

- **BREAKING** (requirements, not saves): "Town center market panel", "Inspector callout beside the building", "Rival market in the inspector", "Signature inspector", "The inspector warns of a house about to decline", "Inspector uses culture tier names" and `rendering-2_5d` / "Road-access marker" change.
- The open change `phone-thumb-bar` planned another market for iPhone in its section 6 ("Town market on iPhone", "The iPhone market starts short"). This change replaces those two requirements, and they are removed there.

Not part of this change: prices, limits, what the market trades, the game's save, and the rest of the docked callout of `phone-thumb-bar`. #634 merges first with today's card; nothing waits for this change.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `platform-shells`: what a building's card shows, the Market button, the market sheet and panel, and the market on Apple TV.
- `rendering-2_5d`: the card names a missing road as a problem instead of in a "Road:" line.

## Impact

- `Packages/CityUI`: the inspector files, `TownMarketUI.swift`, `RivalMarketUI.swift`, `RegularDeliveryRow.swift` (#634), the banner queue, Esc handling and `Localizable.xcstrings`.
- `Packages/CityCore`: only the town center's English name in `GameData/packs/core.yaml` and the generated file. No rule, no command and no save field changes.
- `design/web`: `Inspector`, `MarketPanel`, `RivalMarketPanel`, a new `MarketSheet`, `GameScreen`, and their previews. Republish them to the design system after each merge.
- No new package, asset or build tool.
