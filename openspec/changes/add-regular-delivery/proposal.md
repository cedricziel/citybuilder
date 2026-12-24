## Why

In an island game a player without a ship buys the luxury by hand (`add-reason-to-sail` D6). The scripted buyer needs about one tap a minute on "Buy 5" before the Renaissance, two to three in it and five to six from the Industrial age on. It opens the town center, scrolls to the beer and taps, season after season. A player who forgets it for a season loses merchants. That is a chore, not a decision.

A delivery that buys the full import would go too far. Then a player without a ship has more merchants than one who sails, and the milestone loses its reason to sail (design, D1). So the delivery is small: it covers the everyday need of a small quarter, and the ship stays the way to a large one.

## What Changes

- In an island game the player can switch on a **regular delivery** of their culture's luxury at the market of the home town. It is off at the start.
- On the first tick of every season it buys up to 3 units before the Renaissance and up to 7 from the Renaissance on, at the import's price. It counts against the import's limit, like a purchase by hand.
- It buys only what the home island's stores lack to hold that amount, and it never takes the treasury below $500.
- The player can still buy the rest of the import by hand: nothing more before the Industrial age, and 17 a season from then on.
- The market section shows the switch, the amount and the price, and says why the last delivery was short.

The name is "regular delivery" ("Regelmäßige Lieferung") and not "standing order", because "orders" are already the crown's requests.

## Capabilities

### New Capabilities
- (none)

### Modified Capabilities
- `town-market`: new "Regular delivery of the luxury".
- `platform-shells`: new "Switching the regular delivery".

## Impact

- **CityCore**: one command, one field in `IslandGame`, one number on each age in `packs/ages.yaml`, a step after the season's limits reset.
- **CityUI**: one control in the town center's market section. Option A of the [canvas](https://claude.ai/artifact/Qcx3pKf1ugcuaj1adRJUfp), a switch under the beer row, is approved.
- **Saves**: one new optional field. A save without it loads with the delivery off. No version bump.
- **Balance**: the import's limits and price stay as they are. The scripted player already buys the full import without missing a season, so the sweeps of `add-reason-to-sail` keep their meaning.
- **Order of work**: nothing is built before #598 is fixed. In today's towns tools and bread run short before beer does, so neither the delivery nor a ship changes much there (design, D1).
- **Archive order**: after `add-reason-to-sail`, which adds "Luxury import".
- **Out of scope**: a delivery of wood, planks or food, a delivery in games without islands, and selling on a schedule.
