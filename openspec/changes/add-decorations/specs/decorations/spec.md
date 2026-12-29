## ADDED Requirements

### Requirement: Eight pieces
The game data SHALL define eight decorations: paving ($10), hedge ($15), flower bed ($20), bench ($20), tree ($25), lamp ($30), fountain ($400) and statue ($600). The fountain SHALL take 2 × 2 tiles and every other piece one. They SHALL cost no goods, need no research, have no upkeep and no building time, and be there in every culture and age. The price SHALL be the same at every difficulty.

#### Scenario: Prices and sizes
- **WHEN** the decorations in the game data are queried
- **THEN** there are eight with these prices, the fountain takes 2 × 2 tiles and the others one

#### Scenario: From the first minute
- **WHEN** a new game on Hard with $1,000 places a statue on free grass
- **THEN** the statue stands on the next tick and the till holds $400

### Requirement: Where a decoration may stand
A decoration SHALL stand on free grass, beach or forest of an island the player owns. It MUST NOT stand on water, on rock, on a building, on a road or on another piece. Lamp, bench, statue and fountain SHALL also be allowed on paving, and paving SHALL be allowed under them. A building or a road MUST NOT be placed on a tile that holds a piece.

#### Scenario: Refused ground
- **WHEN** the player places a hedge on water, rock, a road, a house and a rival's island
- **THEN** each is refused and no money moves

#### Scenario: A lamp on paving
- **WHEN** a lamp is placed on paving, and paving is laid under a bench that stands on grass
- **THEN** both tiles hold the paving and the piece

#### Scenario: A tree needs soil
- **WHEN** a tree is placed on paving
- **THEN** it is refused because it needs soil

#### Scenario: A house does not replace a garden
- **WHEN** a house is placed over a flower bed
- **THEN** it is refused as on a taken tile, and the flower bed stays

#### Scenario: The wood comes back
- **WHEN** a bench is placed on a forest tile and removed again
- **THEN** the tile is forest

### Requirement: A row is one command
One command SHALL place a kind on a list of tiles in one tick, in the order given. Tiles where it is not allowed SHALL be left out. At the first piece the till can't pay, the row SHALL end, and what stands SHALL stay.

#### Scenario: A row with a gap
- **WHEN** six trees are placed in one command and a house stands on the third tile
- **THEN** five trees stand and $125 is paid

#### Scenario: The money ends the row
- **WHEN** six trees are placed with $110 in the till
- **THEN** four trees stand and the till holds $10

### Requirement: Paving is no road
Paving MUST NOT join the road graph. Carriers, porters and watchmen MUST NOT use it, and it MUST NOT connect a building.

#### Scenario: A house beside paving
- **WHEN** paving leads from a road to a house that no road touches
- **THEN** the house still counts as without a road

#### Scenario: Paving does not close a road gap
- **WHEN** one missing road tile between a sawmill and the warehouse is paved
- **THEN** no carrier crosses it

### Requirement: Removing gives everything back
Removing a decoration SHALL credit its full price and free its tiles. On a tile with paving below, the piece SHALL go first and the paving SHALL stay, unless the command asks for both. Any tile of a fountain SHALL stand for the whole fountain. Demolishing a building SHALL keep its refund of half the price.

#### Scenario: Six trees
- **WHEN** six trees are removed in one command
- **THEN** $150 is credited and the six tiles are free

#### Scenario: First the lamp, then the paving
- **WHEN** a tile with a lamp on paving is cleared twice
- **THEN** the first time $30 is credited and the paving stays, and the second time $10

#### Scenario: No money from nothing
- **WHEN** 200 random commands place, remove and undo decorations
- **THEN** the till has changed by exactly the price of the pieces that stand

### Requirement: Undoing decorations
The pieces of one command inside an undo step SHALL be one offer. Undoing it SHALL remove all of them and credit what they cost. The offer SHALL end at the next placement, demolish or removal and after 300 ticks. If any piece of it is gone, undoing SHALL do nothing.

#### Scenario: One undo for the avenue
- **WHEN** twelve trees are placed in one step and the step is undone
- **THEN** all twelve are gone and $300 is back

#### Scenario: Paving stays under an undone lamp
- **WHEN** a lamp is placed on older paving in a step and the step is undone
- **THEN** the paving stays

#### Scenario: Removing ends the offer
- **WHEN** a row is placed in a step and one of its trees is removed
- **THEN** there is no offer

### Requirement: Fire leaves decorations alone
A decoration MUST NOT catch fire, spread it or burn down.

#### Scenario: The garden stays
- **WHEN** a house with a hedge and a tree beside it burns down
- **THEN** the hedge and the tree stand beside the ruins

#### Scenario: A hedge keeps houses apart
- **WHEN** a house burns past its spread time and the next house stands behind one row of hedge
- **THEN** the next house has not caught fire

### Requirement: Rivals build no decorations
A rival MUST NOT place a decoration, and the player MUST NOT place or remove one on a rival's island. A game in which the player places none SHALL play exactly as before.

#### Scenario: An hour with rivals
- **WHEN** an island game with three rivals runs for an hour without the player placing a decoration
- **THEN** the world holds no decoration and equals one from before this change

### Requirement: A street the family loves
The world SHALL answer, when asked, whether a house has at least three different kinds of decoration within 3 tiles of its footprint. The answer MUST NOT change taxes, needs, growth or any other rule.

#### Scenario: Three kinds
- **WHEN** a house has two trees, a bench and a lamp within 3 tiles
- **THEN** the answer is yes, and with two trees and a bench it is no

#### Scenario: Only words
- **WHEN** two equal towns run for ten minutes and one has decorations at every house, on tiles nothing else uses
- **THEN** taxes, residents and goods are the same
