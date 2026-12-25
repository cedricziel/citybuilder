## ADDED Requirements

### Requirement: Regular delivery of the luxury
In an island game a `setRegularDelivery(on)` command SHALL switch a delivery of the luxury of the player's culture on or off; it SHALL be off at the start. While it is on, the market SHALL sell to the home island's town center on the first tick of every season, after the seasonal limits reset, and once when it is switched on. It SHALL buy up to 3 units before the Renaissance and up to 7 from the Renaissance on, less what the home island's stores hold already, under the rules of a purchase by hand, and only as far as the purchase leaves the balance at $500 or more. When the money, the room or the season's limit covers only part of the delivery, it SHALL buy that part. In every other game the command SHALL change nothing. The amounts SHALL be content.

#### Scenario: A delivery comes with the season
- **WHEN** the delivery is on in the Renaissance, the home stores hold no beer, the player has $1,000 and a season begins
- **THEN** the home town center gains 7 beer, the balance drops by $224

#### Scenario: Switching it on delivers at once
- **WHEN** the player switches the delivery on in the middle of a season of the Medieval age with no beer in store
- **THEN** 3 beer are bought, and none more this season

#### Scenario: A delivery counts against the season's limit
- **WHEN** the delivery brought 7 beer in the Industrial age and the player asks to buy 30 more
- **THEN** 17 beer are bought

#### Scenario: Stores that hold enough get no delivery
- **WHEN** the delivery is on in the Renaissance, the home stores hold 5 beer and a season begins
- **THEN** 2 beer are bought

#### Scenario: The delivery leaves the treasury its floor
- **WHEN** the delivery is on in the Renaissance, the home stores hold no beer, the player has $570 and a season begins
- **THEN** 2 beer are bought and the balance is $506

#### Scenario: No delivery at the floor
- **WHEN** the delivery is on in the Renaissance, the home stores hold no beer, the player has $531 and a season begins
- **THEN** nothing is bought and the balance stays at $531

#### Scenario: Full stores get no delivery
- **WHEN** the delivery is on and the home stores have no room for beer as a season begins
- **THEN** nothing is bought and no `marketTraded` event is emitted

#### Scenario: No delivery in other games
- **WHEN** the player of a single-island game sends `setRegularDelivery(on)`
- **THEN** nothing changes, and no beer is bought when the next season begins

#### Scenario: The delivery survives save and load
- **WHEN** an island game with the delivery on is saved and loaded, and a season begins
- **THEN** the delivery comes

#### Scenario: Older saves have no delivery
- **WHEN** an island game saved before the delivery existed is loaded
- **THEN** the delivery is off

#### Scenario: A ship brings more than the delivery
- **WHEN** the scripted player plays island games with seeds 0 to 4 on Normal in which food, planks, bread, tools and cloth never run out, once with the delivery alone and once with a ship alone
- **THEN** the player with the ship has at least 1.25 times the merchants from year 6 to 8, on average over the seeds
