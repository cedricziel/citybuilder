## Why

A new player can get stuck before the first sawmill. The sawmill costs 4 wood and 1 plank, and only a sawmill makes planks. A bought plank goes to the oldest waiting site, so a house that waits takes every plank the player buys, and the sawmill never gets its one (#837). Rivals do not have this trap: their first sawmill needs no materials.

## What Changes

- **BREAKING (balance):** while the player owns no other sawmill, standing or being built, their sawmill needs no plank. It still needs its 4 wood and its price.
- The waiver is fixed when the sawmill is placed and saved with it.
- The build tray, the placement bar, the cost beside the ghost, the site's card and the stocks page show the cost this sawmill has.

Considered and not chosen: serving the sawmill's site first (the player still has to buy the plank, and it needs a priority rule), and no plank for any sawmill (changes balance for every game).

Not in this change: #839.

## Capabilities

### New Capabilities
- (none)

### Modified Capabilities
- `buildings-and-construction`: the player's first sawmill needs no plank.
- `platform-shells`: costs are shown for the building at hand.

## Impact

- **CityCore:** an optional saved field on `Building`, read by placement, waiting sites, carriers and statistics. No save version change.
- **CityUI:** build tray, placement bar, ghost cost, site card, stocks page. No new text.
- **design/web:** none; no component shows the sawmill's cost.
- **Canvas:** none; no new screen or layout, only different numbers.
- **Dependencies, build tools:** none.
