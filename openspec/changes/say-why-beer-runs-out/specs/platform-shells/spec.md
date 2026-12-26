## ADDED Requirements

### Requirement: The game says why a family moved back down
When the simulation reports the first family that lost the luxury, the game SHALL show one banner. It SHALL say that a family moved back down, that none of the luxury is left, and that a ship can bring its crop from the island of the player's where the crop grows, by name. While the market still sells some this season, it SHALL say that the player's stores have none instead of that none is left. Its one button, "Show me <island>", SHALL do what the same button of "A house asks for the luxury" does. When the crop grows on none of the player's islands, the banner SHALL say instead when the market has more, or that the market still has some, and its button SHALL open the market. A cross and 20 seconds of play SHALL close it. It SHALL NOT pause the game or take the focus, and SHALL wait while another banner or a panel has the player's attention. It SHALL NOT show when a ship brings the luxury or its raw good home by the time it could, nor while one of the player's stores holds the luxury then.

#### Scenario: The banner names the way out
- **WHEN** the first family falls back for want of beer and hops grow on Kelpwall
- **THEN** the banner "A family moved back down" reads "There is no beer left. A ship can bring hops from Kelpwall."

#### Scenario: The banner names the ship while the market has beer
- **WHEN** the first family falls back, hops grow on Kelpwall and the market still sells beer this season
- **THEN** the banner reads "Your stores have no beer. A ship can bring hops from Kelpwall."

#### Scenario: The banner leads to the ship
- **WHEN** the player taps "Show me Kelpwall" in it
- **THEN** the camera shows a port site on Kelpwall and the "Set sail" steps start

#### Scenario: Without an island the banner leads to the market
- **WHEN** the first family falls back in winter, the market is sold out and hops grow on none of the player's islands
- **THEN** the banner reads "There is no beer left. The market has more in spring." and its button opens the market

#### Scenario: Without an island a market with beer is named
- **WHEN** the first family falls back, hops grow on none of the player's islands and the market still sells beer this season
- **THEN** the banner reads "Your stores have no beer. The market still has some." and its button opens the market

#### Scenario: A route set up meanwhile silences the banner
- **WHEN** the banner waits behind a panel, and the player starts a route that brings hops home before closing it
- **THEN** no banner is shown

#### Scenario: Beer bought meanwhile silences the banner
- **WHEN** the banner waits behind a panel, and the player buys beer before closing it
- **THEN** no banner is shown, because the stores hold beer

### Requirement: The house card says why the luxury is missing
In an island game the card of a player's house that lacks only the luxury SHALL say why, for as long as that is so, also after its family has fallen back. A house of citizens SHALL first say that only the luxury is missing to move up, in place of the line about the next tier. A house of merchants SHALL first show its shortage as before.

The reason SHALL say until which season the market is sold out, by the market's own rule for the season, and then, by what the simulation finds: on which island of the player's the crop grows; how much of it waits there while a ship has no route; that what a ship brings is not enough; or that the crop grows on none of the player's islands. When it names an island or the ship, the card SHALL offer "Show me <island>", which does what the banner's button does. While the market still has some, the reason SHALL be only that, with a button that opens the market. While the first cargo is on its way, or landed crop waits at home, the reason SHALL be only the market's sentence. The card SHALL NOT show the line about the luxury's tax together with this reason.

#### Scenario: The card names the season and the island
- **WHEN** a full house of citizens lacks only beer in winter, the market is sold out and hops grow on Kelpwall
- **THEN** its card reads "Only beer is missing to move up." and "The market is sold out until spring. Hops grow on Kelpwall." with "Show me Kelpwall"

#### Scenario: The reason outlasts the fall
- **WHEN** a house of merchants without beer shows the reason and falls back to citizens
- **THEN** its card still shows the reason

#### Scenario: Hops that wait are counted
- **WHEN** 12 hops wait on Kelpwall and the player's ship has no route
- **THEN** the card reads "12 hops wait on Kelpwall, and your ship has no route."

#### Scenario: A ship that brings too little is named
- **WHEN** a ship has brought hops home, sails on, no hops are left at home and a house of merchants is short of beer
- **THEN** the card reads "What your ship brings is not enough."

#### Scenario: Beer in the market comes first
- **WHEN** a house lacks only beer and the market still sells some this season
- **THEN** the card reads "The market still has beer." with a button that opens the market, and names no island

#### Scenario: One line about beer
- **WHEN** a house of citizens shows the reason
- **THEN** its card does not say what beer would bring in tax

### Requirement: The market compares what it sells with what the town drinks
In an island game, while the player has inhabited houses of merchants, the luxury SHALL have one line under its trade buttons. It SHALL say how many the market sells each season under the limit in force, and how many the merchants drink in a season at most. Other goods SHALL stay as they are.

#### Scenario: The market compares what the merchants drink
- **WHEN** the player has one inhabited house of merchants in the Medieval age
- **THEN** the market reads "3 each season. Your merchants drink up to 6."

#### Scenario: The line follows the age
- **WHEN** the player has four inhabited houses of merchants in the Renaissance
- **THEN** the market reads "10 each season. Your merchants drink up to 24."

#### Scenario: No merchants drink nothing
- **WHEN** the player has no house of merchants
- **THEN** the market says nothing about what they drink

### Requirement: Research counts the residents for the next age
The technology that opens the next age SHALL say how many residents of the needed tier or above the player has, next to how many it needs.

#### Scenario: The count stands next to the need
- **WHEN** the player is in the Renaissance with 23 merchants and opens Research
- **THEN** steam power requires "Printing Press, 40 merchants (you have 23)"

#### Scenario: Later ages show no count
- **WHEN** the player is in the Medieval age with 12 merchants and opens Research
- **THEN** steam power requires "Printing Press, 40 merchants"
