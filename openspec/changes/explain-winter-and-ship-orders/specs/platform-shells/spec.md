## ADDED Requirements

### Requirement: A note warns of a hungry winter
On the first tick of autumn, when the food of the player's most peopled island will not last the winter, the session SHALL show a note card that names the farms, the people they feed in winter and the people who live there. It SHALL show only when no recorded winter was lived through with residents, when the last winter ended with fewer residents than the autumn before, or when the player's towns have more residents than at the end of that winter. Its button SHALL move the camera to that island's town and open the build tray at the farm. With towns on more than one island, the card's title SHALL name that town. It SHALL show at most once per autumn and SHALL NOT pause the game.

#### Scenario: Build a farm shows the town the card is about
- **WHEN** the camera is out on another island and the player taps "Build a farm"
- **THEN** the camera moves to the town the card warns, and the build tray opens at the farm

#### Scenario: With a second island the card names its town
- **WHEN** autumn begins in a town that will go hungry, and the player has buildings on a second island
- **THEN** the card's title reads "Winter is coming to" and the town's name

#### Scenario: The first winter with people
- **WHEN** autumn begins in a town with 3 farms on its road, 18 residents, no food in store and no earlier winter with residents
- **THEN** the card reads "Your 3 farms will feed about 7 people, and you have 18."

#### Scenario: Enough food stays quiet
- **WHEN** autumn begins and the food will last the winter
- **THEN** no card shows

#### Scenario: A town that knows its winters
- **WHEN** autumn begins, food will not last, the last winter ended with as many residents as the autumn before, and no more people live there now
- **THEN** no card shows

#### Scenario: The town has outgrown its last winter
- **WHEN** autumn begins, food will not last, the last winter ended with the 14 residents it began with, and 18 live there now
- **THEN** the card shows

#### Scenario: People left last winter
- **WHEN** autumn begins, food will not last, and the last winter ended with 13 residents after an autumn with 30
- **THEN** the card shows again

#### Scenario: An old save's town
- **WHEN** a save from before this change is loaded in summer, with a winter in its statistics that lost nobody
- **THEN** no card shows in the following autumn

#### Scenario: The button leads to the farm
- **WHEN** the player taps "Build a farm" on the card
- **THEN** the build tray is open at the farm

### Requirement: Hunger is told once a shortage
When a resident leaves one of the player's houses because food ran short, the game SHALL show a note card, "People are leaving hungry", whatever island the camera is on. It SHALL say that the house has no food and that bread does not replace it, and in winter and spring SHALL name winter when winter is the main cause (`goods-and-production`). Its button SHALL select that house and bring it into view. The note SHALL come once for a shortage: not again until a season has passed without anyone leaving hungry.

#### Scenario: People leave hungry
- **WHEN** a resident leaves a house that has run out of food
- **THEN** the note shows, and "Show me" selects the house and moves the camera to it

#### Scenario: Once for a shortage
- **WHEN** residents keep leaving hungry within a season of each other
- **THEN** one note shows

#### Scenario: A later shortage
- **WHEN** a season passes without anyone leaving hungry, and then a resident leaves hungry
- **THEN** the note shows again

### Requirement: A hungry house names winter
In winter, the problem of a player's house short of food SHALL read "Short of food: farms give half in winter" when winter is the main cause of the island's shortage (`goods-and-production`). Otherwise, and in every other season, the text SHALL stay as it is.

#### Scenario: Winter is the larger part
- **WHEN** a house runs short of food in winter on an island with 3 farms on the town's road and 18 residents in three houses
- **THEN** its card reads "Short of food: farms give half in winter"

#### Scenario: Far too few farms in any season
- **WHEN** a house runs short of food in winter on an island with 1 farm and 18 residents in three houses
- **THEN** its card reads "Short of food: residents will leave" or "Short of food: residents are leaving"

#### Scenario: An exact match names winter
- **WHEN** a house runs short of food in winter on an island with 4 farms on the town's road and 30 residents in five houses of 6
- **THEN** its card reads "Short of food: farms give half in winter"

#### Scenario: People leaving keep the text
- **WHEN** the island with 3 farms falls from 18 to 10 residents during the winter, and a house is still short of food
- **THEN** its card still reads "Short of food: farms give half in winter"

#### Scenario: Spring takes the reason away
- **WHEN** spring begins and that house is still short of food
- **THEN** the text no longer names winter

### Requirement: Orders by ship name the player's own ship
The banner and the card of an offer that goes by ship SHALL say that the player's own ship has to bring the goods. Every banner for an offer SHALL say where to accept it in the words of the screen's own button or menu line, and before which season: the one at whose start the offer lapses. No text the player reads SHALL call the Orders screen "the board".

#### Scenario: The banner of a neighbour's offer
- **WHEN** Tidemoor offers an order for 50 food in winter on an upright iPhone
- **THEN** the banner says "Your own ship has to bring it." and "Accept it under "Orders" in the menu before spring."

#### Scenario: The card of a neighbour's offer
- **WHEN** that offer ends with summer
- **THEN** its card reads "With your own ship to Tidemoor. Offer ends with summer"

#### Scenario: A screen with an Orders button
- **WHEN** the same offer comes on an iPad whose top bar shows the Orders button
- **THEN** the banner says "Accept it under "Orders" before spring."

#### Scenario: The banner of the crown's offer
- **WHEN** the crown orders planks in winter and the player plays in German on an upright iPhone
- **THEN** the banner ends with "Vor dem Frühling unter „Aufträge“ im Menü annehmen."

### Requirement: An accepted order by ship says what to do
The card of an accepted order by ship SHALL say to plan a route under "Ships & islands", what to load and in which town to unload it, until a route of the player's unloads that good there. While every ship of the player's has a route, it SHALL add that a shipyard builds another ship. The text SHALL NOT be cut off, and accepting an offer SHALL NOT move the cards below, except on a phone in landscape: its short card keeps no room for these lines, and only the first card is in view. At an accessibility text size their room is more than a screen, so an offer by ship SHALL show these words itself, under its buttons.

#### Scenario: A free ship
- **WHEN** the player has accepted Tidemoor's order for food and a ship lies at anchor without a route
- **THEN** the card reads "Plan a route under "Ships & islands": load food in your port, unload it in Tidemoor."

#### Scenario: The only ship brings hops home
- **WHEN** the player's only ship sails the home route
- **THEN** the card adds "Your ship is busy. A shipyard builds another."

#### Scenario: The route is planned
- **WHEN** a route of the player's unloads food in Tidemoor
- **THEN** the card reads "Your route brings food to Tidemoor."

#### Scenario: An offer says them at the largest text size
- **WHEN** an offer by ship shows at the largest text size
- **THEN** it says under its buttons what the accepted order will say

#### Scenario: Accepting moves no card
- **WHEN** the player accepts the first of two offers by ship at the largest text size, on any screen but a phone in landscape
- **THEN** the second card keeps its place

### Requirement: The ship words lead to route planning
Where the words on an accepted order's card ask for a route and the player has a port or a ship, choosing them SHALL close the order board and start planning a route. They SHALL take no more room than before, and SHALL read at a contrast of at least 4.5:1 against the card.

#### Scenario: The words lead to route planning
- **WHEN** the player chooses "Plan a route under "Ships & islands": …" on an accepted order's card
- **THEN** the board closes and route planning starts

#### Scenario: A route brings the good already
- **WHEN** the card reads "Your route brings food to Tidemoor."
- **THEN** choosing the words does nothing
