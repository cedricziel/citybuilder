## Context

Boards on the [canvas](https://claude.ai/artifact/KWdnDudTbpdHF3PasJq1KL):

| Board | Shows | Slice |
|---|---|---|
| `lines` | which line goes and which stays, by building | 1 |
| `c-card`, `de-card`, `se-card` | the town center's card on iPhone with the Market button | 1 (lines), 2 (button) |
| `c-market`, `de-market` | the sheet, the wanted good open | 2 |
| `on-market` | sold out for the season, delivery on | 2 |
| `states` | the reasons on a grey button | 2 |
| `se-market`, `se-market-de` | the sheet on 375 by 667 points, English and German | 2 |
| `ax-market` | German at the largest text size | 2 |
| `pad-en`, `pad-de` | the 220 point card, then the market in its place at 350 points | 3 |
| `tv-card`, `tv-market` | Apple TV: focus on Market, then on Buy | 3 |

What the code does today:

- `InspectorViewModel.make` builds one list, `bullets`. The card picks its front lines out of it by the text before the first placeholder (`markerKeys`, `marker(_:)`), and Details lists the rest.
- An empty `bullets` also means "nothing selected" (`CityRootView+Build.swift:383`, `InspectorView.body`). A road or a warehouse without lines would lose its card.
- `BuildingIssue.noRoad` exists only for houses and producers, but the map draws the no-road icon over every building without a road.
- The market trades as much of a quantity as the limit, money, room and stock allow. "Buy 5" can buy 3 today without saying so.
- A banner is on screen for 60 ticks, whether or not a sheet covers it.
- Pausing opens the pause sheet on every platform. `phone-thumb-bar` section 5 changes that on iPhone, and is not built yet.

## Goals / Non-Goals

**Goals:** buy the wanted good with three taps from the map; no trade by a wrong tap; every target at least 44 points on iPhone, iPad and Mac; nothing cut off in German or at the largest text size.

**Non-Goals:** new market rules, a market for rivals' town centers, a new layout for houses and ports.

## Decisions

### D1: The card gets two lists instead of one
`InspectorViewModel` gets `frontLines` and `detailLines`; `calloutKeyLines`, `markerKeys` and `marker(_:)` go. The builders put each line where it belongs, so no code looks for a line by its text. An empty model is one without a `title`, and both places that test `bullets.isEmpty` test that instead.
*Alternative:* keep `bullets` and only drop lines. Rejected: every reworded line would need a new marker, and a card without lines would disappear.

### D2: Details only where something is left
The button shows when `detailLines` is not empty or the building is a port. That is houses and ports. The commission button and the export picker move up front.
Until slice 2 (iPhone) and slice 3 (iPad, Mac, Apple TV) the town center keeps Details for today's market, and it holds nothing else.

### D3: A missing road is a problem on every card of the player's
When the snapshot lists a building of the player's as road-disconnected and it has no other issue, `problem` is the existing text "No road: connect it to a road". This is in CityUI only: `buildingIssues` stays as it is, so no new banner appears. The card then explains the icon the map already shows. A rival's building gets no line: the map marks only the player's, and the player cannot act on a rival's.

### D4: Times instead of ticks and intervals
A tick is a tenth of a second at normal speed, and `clock(ticks:)` already turns ticks into minutes and seconds.
- A house short of a good: the time left is `(grace − intervals) × 100 − tick % 100` ticks. Once the grace is over the line goes, because the problem line says that residents are leaving.
- A physician's herbs: the interval of 100 ticks reads as 10 seconds.

### D5: One view, two frames
`MarketView` holds the header, the rows and the open row. On iPhone it sits in a sheet, elsewhere in a panel. Its model, `TownMarketSection`, keeps the rules for which goods are listed and which are under Other goods, and gets the numbers instead of finished sentences. The state of an open market (`MarketVisit`: the order of the rows, which good is open, the amount per good) belongs to the session, starts new at each opening and is never saved.

### D6: Which good comes first
1. The good the citizens asked for (`world.luxuryWish`): first, open, "Max." chosen, with the heading "Your citizens want beer".
2. No wish, but this town center has a regular delivery: its good first, closed, no heading.
3. Otherwise catalog order, nothing open.

The order is fixed while the market is open, so no row moves under a finger. A good that newly belongs in the list joins at the end, above Other goods.

### D7: The number on the button is the number in the command
The button's amount is the smallest of the choice, what is left this season, what the money pays for and what fits (Buy), or of the choice, what is left and what is in stock (Sell). The same number goes into the command. No core change.
Between the tap and the tick (a tenth of a second) a price can change with the season; the trade then uses the new price. That is so today.

Reasons for a grey Buy button, the first that applies: game over, not sold here, sold out this season, stores full, not enough money. For Sell: game over, not wanted here, nothing in stock, no more wanted this season.

### D8: What happens to an open market
The game goes on while the market is open, as it does under "Ships & islands", and prices, stock and limits follow it.

| Event | iPhone sheet | iPad, Mac, Apple TV panel |
|---|---|---|
| An ordinary message | waits, and shows after the sheet closes, unless it has lapsed | shows on the map as today |
| An urgent message ("Fire!") | shows at the bottom of the sheet for its usual time, in the same view as on the map | shows on the map as today |
| A card that stops the game (deficit, backup), a chapter card, the win sheet, the pause menu | closes the market, then shows | the same |
| The game is over | closes the market; the Market button is grey and says why | the same |
| The town center is gone or burns | closes the market | the same |

The banner in the sheet is a bottom inset: the list gets shorter, and nothing above it moves.
*Alternative:* close the sheet for every message. Rejected: it would close under the player's finger several times a season.
*Alternative:* let messages run out behind the sheet, as under today's sheets. Rejected: a fire would go unseen.

A game that pauses in place (`phone-thumb-bar` section 5) keeps the market usable and applies each trade at once. The market must not test `isPaused` itself; it closes when the pause menu opens.

### D9: Panel on iPad, Mac and Apple TV
The panel takes the card's place at `portWidth` (350 points) on iPad and Mac, and stands at the right edge on Apple TV, 820 points wide. It is not a sheet, so the map and the bars stay usable. Its top edge stays where it was at opening; when the free area shrinks, only its height does. Done, Esc and the remote's Back return to the card.
It opens at the card's top, or higher where that would leave it less than 360 points: a card low on the screen would otherwise hold a panel with no room for an open good. A panel to the left of its building keeps the card's right edge, so it grows away from the building. At accessibility text sizes it opens at the free area's top and takes the whole height, so that more than one good fits.
On Apple TV the map is dimmed behind the panel, as on the `tv-market` board.
The panel is not offered in an iPad window under 500 points: that window has the iPhone layout, and so the sheet.

### D10: No developer words, and "Town center" in full
The name changes in `core.yaml`. `spokenName` keeps its English exception: other palette labels are still short ("Lumberjack", "Charcoal"), and a sentence names those buildings in full. At 220 points the title may wrap to two lines; it is never scaled down.

## Risks / Trade-offs

- [Slice 2 grows past 500 lines] → Move the banner and closing rules (tasks 2.6 and 2.7) into a PR of their own, right after it. The sheet can merge first, because today's sheets hide messages in the same way.
- [Two sheets from one root: a chapter card that opens while the market closes may be dropped] → Task 2.7 tests it by hand. If it is dropped, present the second one from the first one's `onDismiss`, as the pause sheet does.
- [A focus section of the HUD lies over the panel, as the left column's did over the card in #637] → #637 is fixed in a PR of its own that merges first. Slice 3 checks that no focus section overlaps the panel.
- [#646 changes the same card to keep its buttons still] → Merge it before slice 1, or rebase on it; `CalloutHold` compares `bullets`, which D1 removes.
- [`phone-thumb-bar` also modifies "Inspector callout beside the building", "Inspector callout width" and "Town center market panel"] → Its copies are older than the spec already. Whoever archives second copies the text from the spec first.
- [Some texts are on no board] → They are marked "new" in the tables in `tasks.md`. They are short lines in places the boards show.

## Migration Plan

Each slice works on its own and can be reverted on its own. Saves don't change.
