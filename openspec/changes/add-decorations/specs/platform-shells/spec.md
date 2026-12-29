## MODIFIED Requirements

### Requirement: Build categories, rail and drawers

The build controls SHALL offer three categories of buildings, Town, Gather and Craft, and the Decor section (see "The Decor section"), followed by Road and Demolish. Every player-buildable kind except the road MUST belong to exactly one category. Tapping a category SHALL open its drawer, and tapping the open category again SHALL close it. On iPhone one tray SHALL take the place of the drawers (see "Build tray on iPhone"). Opening a sheet SHALL close the drawer.

#### Scenario: Kinds sort into categories
- **WHEN** the category of the house, the lumberjack hut, the sawmill and the road is queried
- **THEN** they are Town, Gather, Craft and none

#### Scenario: Every buildable kind has one category
- **WHEN** the categories of every palette kind other than the road are queried
- **THEN** each kind has a category, and the three drawers together list each kind once

#### Scenario: Picking a drawer tile arms and closes
- **WHEN** the player opens the Craft drawer on an iPad and picks the sawmill
- **THEN** the sawmill tool is armed, no drawer is open, and Craft is highlighted

#### Scenario: Locked drawer tile does nothing
- **WHEN** the player opens the Gather drawer on an iPad and picks the mine before Mining is researched
- **THEN** no tool is armed and the Gather drawer stays open

#### Scenario: Arming clears the selection
- **WHEN** a building is selected and the player arms the road
- **THEN** nothing is selected

#### Scenario: Rail hotkeys
- **WHEN** the rail's hotkeys are queried
- **THEN** Town is 1, Gather is 2, Craft is 3, Decor is 4, Road is R and Demolish is X

## ADDED Requirements

### Requirement: Arming from a drawer
A drawer SHALL list its visible kinds with sprite, name, cost and lock state. Picking a kind SHALL arm that tool and close the drawer; on iPhone the tray SHALL stay open. A locked kind MUST be shown dimmed with a lock and MUST NOT arm. Arming any build or demolish tool SHALL clear the selection. With no drawer open, the category of the armed kind SHALL be highlighted.

#### Scenario: A decoration arms like a building
- **WHEN** the player opens the Decor drawer on an iPad and picks the hedge
- **THEN** the hedge is armed, no drawer is open, and Decor is highlighted

### Requirement: Keys for the build controls
On the Mac the keys 1, 2, 3 and 4 SHALL open the Town, Gather, Craft and Decor drawers, R SHALL arm the road and X SHALL arm demolish.

#### Scenario: Key 4 on the Mac
- **WHEN** a Mac player presses 4 twice
- **THEN** the Decor drawer opens and closes again

### Requirement: The Decor section
The build controls SHALL have a fourth section, Decor, after Craft: a button in the iPhone's bar while the tray is open, in the iPad's and the Mac's rail and on Apple TV. It SHALL list the eight decorations with picture, name and price, in this order: paving, tree, hedge, flower bed, lamp, bench, statue, fountain. None SHALL be locked.

#### Scenario: Decor in the tray
- **WHEN** the player opens the tray on iPhone and taps Decor
- **THEN** the paving is the leading tile, the other seven follow, and Decor is highlighted

### Requirement: Room for Decor in the iPhone's bar
The iPhone's resting bar SHALL stay as it is. With the tray open on a screen 375 points wide, Pause and Speed SHALL keep their place and width, every button SHALL be at least 40 points wide and 44 points high, and no label SHALL be cut off in English or German.

#### Scenario: Seven buttons in German
- **WHEN** the bar with an open tray is laid out 375 points wide in German
- **THEN** "Fertig", "Stadt", "Sammeln", "Handwerk", "Deko", "Pause" and "Tempo" all fit, and Pause has the frame it has at rest

#### Scenario: The resting bar
- **WHEN** the tray is closed on iPhone
- **THEN** the bar shows Build, Demolish, Road and Stocks, as before

### Requirement: One piece at a time
With a decoration armed, a tap or select SHALL place it at once and keep it armed. Statue and fountain SHALL wait for confirmation where buildings do. A refused tap SHALL say why, as for a building. While a house touches paving but no road, its notice about the missing road SHALL say that carts need a road.

#### Scenario: Three trees
- **WHEN** the player taps three free tiles with the tree armed
- **THEN** three trees are placed and the tree is still armed

#### Scenario: A fountain waits for the tick
- **WHEN** an iPhone player taps the map with the fountain armed
- **THEN** its ghost and the placement bar show, and no command is sent before the confirmation

#### Scenario: A tree on paving
- **WHEN** the player taps paving with the tree armed
- **THEN** the message says that trees need soil

#### Scenario: Paving to the door
- **WHEN** the player opens the card of a house that touches paving and no road
- **THEN** it says that carts need a road

### Requirement: One tap removes a piece
The demolish tool's tap or select on a decoration, and "Remove" in the tile menu, SHALL remove the top piece at once, without a question, on every device. The message SHALL name the money that came back.

#### Scenario: No question for one tree
- **WHEN** an iPhone player taps a tree with the demolish tool
- **THEN** one removal is sent, no question opens, and $25 is named

#### Scenario: The tile menu
- **WHEN** the player long-presses a bench
- **THEN** the menu offers "Remove Bench"

### Requirement: Undo for decorations
The undo pill, the Mac's Edit menu and the hold on Apple TV SHALL offer the last placed piece or row, with its count, its name and its price, under the rules of "Undo after placing".

#### Scenario: The pill counts the trees
- **WHEN** six trees were placed in one row
- **THEN** the pill reads "6 trees planted" with $150, and its button takes back all six

### Requirement: A row with one finger
With a decoration other than statue and fountain armed, a drag SHALL show a straight row along the nearest map axis, and place it with one command when the finger lifts. A drag that starts on a road SHALL follow it and show both sides. Trees and lamps SHALL stand on every second tile, hedge, flower bed and bench on every tile, and paving SHALL fill the rectangle between start and end. On Apple TV, select SHALL set the start and a second select the end.

#### Scenario: An avenue
- **WHEN** the player drags the tree along five tiles of a straight road with free grass on both sides
- **THEN** six see-through trees show, the label reads "6 trees · $150", and lifting places them with one command

#### Scenario: A hedge on grass
- **WHEN** the player drags the hedge over five free grass tiles in a line
- **THEN** five hedges are placed

#### Scenario: A square
- **WHEN** the player drags the paving from one corner to the other of 4 × 3 free tiles
- **THEN** twelve paving tiles are placed for $120

#### Scenario: On Apple TV
- **WHEN** the player presses select on a grass tile with the hedge armed, moves four tiles along one axis and presses select again
- **THEN** five hedges are placed

### Requirement: The row says what it costs
Beside the finger, a label SHALL name how many pieces will stand and what they cost. Tiles where the piece is not allowed SHALL be left out without a message. When the till pays for fewer pieces, only these SHALL show, and the label SHALL say so. A drag that a second finger or the system takes away SHALL place nothing.

#### Scenario: Not enough money
- **WHEN** an avenue of six trees is dragged with $110 in the till
- **THEN** four trees show, and the label says that this is all the money

#### Scenario: A second finger
- **WHEN** a second finger lands while the row shows
- **THEN** the row is gone and nothing is placed

### Requirement: Removing a row
A drag with the demolish tool SHALL remove the decorations it crosses, with the paving below them, under the rule that roads have on the same device. On iPhone they SHALL be outlined, and one question SHALL open when the finger lifts, with the number and the money that comes back; roads in the same drag SHALL be part of the same question. On the other devices they SHALL go as the pointer crosses them.

#### Scenario: Six trees on iPhone
- **WHEN** an iPhone player drags the demolish tool over six trees and lifts
- **THEN** one question reads "Remove 6 trees?" and "You get all $150 back.", and nothing is gone before the answer

#### Scenario: Roads and trees together
- **WHEN** the drag on iPhone crosses three road tiles and two trees
- **THEN** one question names both, with $56 back

#### Scenario: On the Mac
- **WHEN** a Mac player drags the demolish tool over a hedge and a sawmill
- **THEN** the hedge is gone and the sawmill stays

### Requirement: The house card loves the street
The card of an inhabited house with at least three different kinds of decoration within 3 tiles SHALL say "They love their street." Without them it SHALL say nothing about decorations. The line SHALL show no number.

#### Scenario: A pretty street
- **WHEN** the player opens the card of a house with a tree, a lamp and a bench within 3 tiles
- **THEN** it reads "They love their street."

#### Scenario: A plain street
- **WHEN** the player opens the card of a house without decorations near it
- **THEN** the card is as before this change
