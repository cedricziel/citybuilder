## Why

In an island game a town that never sails buys its beer at the market. When the season's beer is used up, families that had become merchants fall back to citizens. The player has money and full stores, sees houses rise and fall, and is told neither that the season's beer is used up, nor when more comes, nor that a ship solves it. Issues #715 and #738.

It happens in every such town. In 30 games of a scripted player that only buys, on Normal, the first family fell back between minutes 15 and 18, and each time the market had sold out. Three of those towns then went round in circles for more than ten minutes in the Renaissance. One of the three never got out within the hour.

A town may be slower if it does not sail. That is what the import limit is for. But the player has to know why.

## What Changes

- **One banner, once per game,** when a family falls back because the luxury ran out and no ship brings it yet: "Out of beer. A family has moved back down. The market sells only 3 a season. Hops grow on Kelpwall." Its button "Show me Kelpwall" does what the first question's button does.
- **The market says when more comes and what the town drinks:** "Sold out this season. 10 more in spring." and "Your merchants drink up to 24 a season."
- **Research says how far the town is:** "40 merchants (you have 23)" for the technology that opens the next age.
- **No rule changes.** The import stays at 3, 10 and 24 a season, and steam power still asks for 40 merchants.

The design compares this with two rule changes. Both would free the three towns. So does a ship: a scripted player that starts to sail when the banner would show has 40 merchants at minutes 30 to 33 in the same three towns.

Out of scope: warnings before a good runs out (#295), a message for goods other than the luxury, games without islands (except the count in Research), towns whose ship brings too little.

## Capabilities

### New Capabilities
- (none)

### Modified Capabilities
- `platform-shells`: the banner, the two lines in the market, the count in Research.
- `population-and-needs`: the game reports the first family that falls back for want of the luxury.

## Impact

- **CityCore:** one new event, one optional value in the save of an island game, one read-only number for what the merchants drink. Balance and pace stay as they are.
- **CityUI:** `GameSession+SailingNotes.swift`, `SailingWords.swift`, `TownMarketUI.swift`, `MarketSheetView.swift`, `ResearchPanel.swift`; about 8 new texts in English and German.
- **design/web:** `SailingNote`, `MarketSheet` and `ResearchPanel` get the new words.
- **Canvas:** one board on [Citybuilder: a reason to sail](https://claude.ai/artifact/3QRYCMAC36bYP4JNG254e4) before any UI code.
- **Dependencies, build tools:** none.
- **Size:** two PRs, core about 120 lines and UI about 250, plus tests.
