## ADDED Requirements

### Requirement: The game says why a family moved back down
When the simulation reports the first family that lost the luxury, the game SHALL show one banner. It SHALL say that the luxury is out, that a family has moved back down, how many the market sells a season under the limit in force, and on which island of the player's the crop grows, by name. "Show me <island>" SHALL do what the same button of "A house asks for the luxury" does. "Not now" and 20 seconds of play SHALL close it. It SHALL NOT pause the game or take the focus, and SHALL wait while another banner or a panel has the player's attention. It SHALL NOT show when a ship brings the luxury or its raw good home by the time it could.

#### Scenario: The banner names the limit and the way out
- **WHEN** the first family falls back for want of beer in the Medieval age and hops grow on Kelpwall
- **THEN** the banner reads "Out of beer" with "A family has moved back down. The market sells only 3 a season. Hops grow on Kelpwall."

#### Scenario: The banner follows the age
- **WHEN** the first family falls back for want of beer in the Renaissance
- **THEN** the banner says that the market sells only 10 a season

#### Scenario: The banner leads to the ship
- **WHEN** the player taps "Show me Kelpwall" in it
- **THEN** the camera shows a port site on Kelpwall and the "Set sail" steps start

#### Scenario: A route set up meanwhile silences the banner
- **WHEN** the banner waits behind a panel, and the player starts a route that brings hops home before closing it
- **THEN** no banner is shown

### Requirement: The market says when the luxury comes back
In an island game the luxury's row SHALL say, when nothing is left to buy this season, that it is sold out, and how many the market sells next season, by the season's name. While the player has inhabited houses of merchants, it SHALL also say how many of the luxury they drink in a season at most: what all of them use in one season when none runs short. Other goods' rows SHALL stay as they are.

#### Scenario: Sold out names the next season
- **WHEN** the player has bought all 10 beer in winter in the Renaissance
- **THEN** the beer's row reads "Sold out this season. 10 more in spring."

#### Scenario: The market compares what the merchants drink
- **WHEN** the player has four inhabited houses of merchants with 8 residents each
- **THEN** the beer's row says that the merchants drink up to 24 a season

#### Scenario: No merchants drink nothing
- **WHEN** the player has no house of merchants
- **THEN** the beer's row says nothing about what they drink

#### Scenario: Other goods keep their words
- **WHEN** the player has bought all the wood of the season
- **THEN** the wood's row reads "Sold out this season"

### Requirement: Research counts the residents for the next age
The technology that opens the next age SHALL say how many residents of the needed tier or above the player has, next to how many it needs.

#### Scenario: The count stands next to the need
- **WHEN** the player is in the Renaissance with 23 merchants and opens Research
- **THEN** steam power requires "Printing press, 40 merchants (you have 23)"

#### Scenario: Later ages show no count
- **WHEN** the player is in the Medieval age with 12 merchants and opens Research
- **THEN** steam power requires "Printing press, 40 merchants"
