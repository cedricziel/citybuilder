## MODIFIED Requirements

### Requirement: Market prices

The market SHALL sell a good to the player at 150% and buy it from the player at 50% of the good's base price, each rounded down and at least $1. A luxury import (see Requirement: Luxury import) SHALL cost its own percentage instead of 150%.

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
While the player's culture's garden yields 0% on the player's home island of an archipelago game, the town market SHALL sell the culture's luxury good to the player at 200% of its base price, rounded down, up to 12 units a season, in place of the good's pack buy limit of 0. Its sell terms SHALL stay those of its pack. There SHALL be no import in a single-island game or in a save whose home island grows every garden. The numbers SHALL be content.

#### Scenario: Beer is imported when hops cannot grow
- **WHEN** a Northern European player in a new archipelago game with $500 and room in the town center asks to buy 4 beer
- **THEN** the town center gains 4 beer and the balance drops by $128

#### Scenario: No import on a single island
- **WHEN** a Northern European player in a single-island game asks to buy 1 beer
- **THEN** nothing changes and no `marketTraded` event is emitted

#### Scenario: Import keeps buying above selling
- **WHEN** the import price of every luxury is compared with the market's sell price, the caravan price and every rival price for that good
- **THEN** the import price is higher than all of them

### Requirement: Luxury import counts like any purchase
The import SHALL count against the player's seasonal ledger like any purchase and SHALL be listed in the snapshot's market with the limits in force for the player. Rival market trades SHALL keep their pack terms.

#### Scenario: Import seasonal limit
- **WHEN** that player has bought 10 beer this season and asks to buy 5 more
- **THEN** 2 beer are bought
