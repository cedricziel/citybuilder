## MODIFIED Requirements

### Requirement: Market prices

The market SHALL sell a good to the player at 150% and buy it from the player at 50% of the good's base price, each rounded down and at least $1. A luxury import (see "Luxury import") SHALL cost its own percentage instead of 150%.

#### Scenario: Town market wood prices
- **WHEN** the market prices of wood are read
- **THEN** the player buys wood at $6 and sells it at $2

#### Scenario: Grain sell price floor
- **WHEN** the market price for selling grain is read
- **THEN** it is $1

#### Scenario: No trade loop makes money
- **WHEN** for every good the market's and the rivals' buy and sell prices and the caravan price are compared
- **THEN** no price at which the player can buy a good is lower than any price at which the player can sell it, so no round trip gains money

## ADDED Requirements

### Requirement: Luxury import
In an island game the town market SHALL sell the finished luxury of the player's culture to the player at 200% of its base price, up to 3 units a season before the Renaissance, 10 in the Renaissance and 24 from the Industrial age on, in place of the good's own buy limit of 0. It SHALL count against the seasonal ledger like any purchase, and SHALL be listed with the limits in force for the player. Its sell terms and the rivals' terms SHALL stay as they are. In every other game there SHALL be no import. The numbers SHALL be content.

#### Scenario: Beer can be bought in an island game
- **WHEN** a Northern European player of an island game with $500 and room in the town center asks to buy 2 beer
- **THEN** the town center gains 2 beer and the balance drops by $64

#### Scenario: The import has a seasonal limit
- **WHEN** that player, in the Medieval age, asks to buy 20 beer in one season
- **THEN** 3 beer are bought

#### Scenario: The import grows with the age
- **WHEN** the same player asks to buy 30 beer in one season in the Renaissance, and again in the Industrial age, with room and money for them
- **THEN** 10 beer are bought in the first season and 24 in the second

#### Scenario: No import in other games
- **WHEN** a Northern European player of a single-island game asks to buy 1 beer
- **THEN** nothing changes and no `marketTraded` event is emitted

#### Scenario: The import never makes money
- **WHEN** the import price of every luxury is compared with the market's sell price, the caravan price and every rival's buy price for it
- **THEN** the import price is higher than all of them

#### Scenario: A player who never sails still advances
- **WHEN** the scripted player plays island games with seeds 0 to 4 on Normal without a ship, a port or a second town
- **THEN** within 60 minutes of play at 1× it has a merchant house, enters the Renaissance and has 40 merchants at once, in every game

#### Scenario: Sailing solves the wish for the luxury
- **WHEN** the scripted player plays the same games and also brings the luxury's crop home by ship
- **THEN** it enters the Renaissance in every game, and from year 6 to 8 a smaller share of its full citizen houses that lack something lacks only the luxury than in the same game without a ship

#### Scenario: Sailing costs no merchants
- **WHEN** the merchants from year 6 to 8 are averaged over those games
- **THEN** the player who sails has at least 90% of the merchants of the one who does not
