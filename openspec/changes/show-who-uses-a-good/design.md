## Context

`GoodFlow` (`Statistics.swift`) holds `made`, `bought`, `sold`, `usedByHouses`, `usedByProduction` and `usedByConstruction` per good and season. `StatisticsHistory` holds the running season and up to 40 finished ones, for the player's whole town. `StocksPanelView` draws a grid of goods without taps; `HUDGoodChip` is its cell.

## Goals / Non-Goals

**Goals:** the player learns in two taps who used a good.

**Non-Goals:** forecasts, charts, numbers per island, new bookkeeping.

## Decisions

### D1: A page inside the panel

A tap on a good replaces the panel's content with the good's page. The panel keeps its place and its close button. Back returns to the list with the same list (short or all) and scroll position. Closing Stocks forgets the page.

- *Option B, a change under every good.* It needs no tap, but shows how much and not who, and makes a crowded grid taller. Rejected.
- *Option C, only the Statistics sheet.* Newcomers don't look there. Rejected as the only place; the sheet stays as it is.

### D2: Two seasons, two groups

Columns: this season, last season. Rows "Made" and "Bought" under "Came in"; "Houses", "Workshops", "Building sites" and "Sold" under "Used by" and "Sold". A row with 0 in both columns is left out. If nothing remains, the page reads "Nothing came in or went out yet". Before the first season has ended, the last season's column is left out.

The figures are the town's, on all islands. With more than one island the page says so in a caption: "On all your islands".

`usedByConstruction` counts a building's materials when it is finished. Goods that lie on an unfinished site appear in the line on waiting sites, not in the row.

### D3: Waiting sites

The page counts the player's sites on the current island whose missing materials include the good, and the units missing. The line shows in the amber of the site's card.

### D4: Texts

| Key | English | German |
|---|---|---|
| `stocks.good.thisSeason` / `.lastSeason` | This season / Last season | Diese Jahreszeit / Letzte Jahreszeit |
| `stocks.good.cameIn` | Came in | Zugang |
| `stocks.good.usedBy` | Used by | Verbraucht von |
| `stocks.good.houses` | Houses | Häusern |
| `stocks.good.workshops` | Workshops | Werkstätten |
| `stocks.good.sites` | Building sites | Baustellen |
| `stocks.good.waiting.one` / `.many` | 1 building site waits for %@ / %1$lld building sites wait for %2$@ | 1 Baustelle wartet auf %@ / %1$lld Baustellen warten auf %2$@ |
| `stocks.good.none` | Nothing came in or went out this season or last | Diese und letzte Jahreszeit ohne Zugang und Verbrauch |
| `stocks.good.allIslands` | On all your islands | Auf allen deinen Inseln |
| `stocks.good.back` | Back to all stocks | Zurück zu den Vorräten |

"Made", "Bought" and "Sold" exist as `stats.figure.*`.

## Determinism

The page reads the snapshot. CityCore stays untouched and framework-free.

## Risks / Trade-offs

- [The panel gets taller on an iPhone SE] → the page scrolls inside the panel, as "All goods" does.
- [A cell that is a button gets smaller than 44 points] → each cell is at least 44 points tall, also in the short list; the panel grows by one row's difference.
- [Numbers of all islands beside a count of one island] → the caption of D2.
