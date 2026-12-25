## ADDED Requirements

### Requirement: The shipyard's card takes orders
The card of the player's operational shipyard SHALL say "No ship on order", "Ship on order" while goods are missing, or "Ship ready in <time>". Without an order it SHALL offer "Order a ship" with the recipe's goods below it; with one, "Cancel the order". The order button MUST NOT be greyed for missing goods. After the end of the game it SHALL be greyed and say "The game is over". A tap SHALL show at once, also while the game is paused.

#### Scenario: The button names the cost
- **WHEN** the player selects a shipyard without an order
- **THEN** its card reads "No ship on order", and the button reads "Order a ship" and "20 wood, 10 planks"

#### Scenario: A ship on its way
- **WHEN** a shipyard with all its goods has 140 of 200 ticks left
- **THEN** its card reads "Ship ready in 0:14" and offers "Cancel the order"

#### Scenario: An order without wood waits
- **WHEN** the player orders a ship and the island has no wood
- **THEN** the order stands, and the card reads "Ship on order" and names wood as what it waits for

#### Scenario: An order while paused
- **WHEN** the player taps "Order a ship" while the game is paused
- **THEN** the button reads "Cancel the order" before the next tick

#### Scenario: No order after the end
- **WHEN** the game is over and the player selects a shipyard without an order
- **THEN** the button is greyed and reads "The game is over"

### Requirement: A port leads to the shipyard the player has
When a port's callout finds no free ship and the player has a shipyard, it SHALL say that a ship can be ordered there, or that one is on order, and offer "Show me the shipyard" in place of a site for a new one. The button SHALL move the camera to the shipyard and open its card. Among several, one with a ship on order SHALL come first, then the lowest entity ID.

#### Scenario: The callout sends the player to order
- **WHEN** the player's only ship is busy with the hops from Kelpwall and their shipyard has no order
- **THEN** the callout says "Order another one at your shipyard.", and its button opens the shipyard's card

#### Scenario: The callout knows of the order
- **WHEN** all ships are busy and a ship is on order
- **THEN** the callout says "Another one is on order at your shipyard."

#### Scenario: No shipyard yet
- **WHEN** no ship is free and the player has no shipyard
- **THEN** the callout offers "Show me a place for a shipyard"
