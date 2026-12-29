## ADDED Requirements

### Requirement: Decorations on the map
Each decoration in view SHALL be drawn as one sprite. Paving SHALL lie flat with the roads. Every other piece SHALL sort by depth with buildings, walkers and wild trees. A tree's shape SHALL follow from its tile, and a bench SHALL face the nearest road or paving beside it. A tap in inspect mode SHALL pass through a piece to the building or tile behind it.

#### Scenario: Behind and in front
- **WHEN** a tree stands one tile behind a house and another one tile in front of it
- **THEN** the first is drawn before the house and the second after it

#### Scenario: The same tree after loading
- **WHEN** a town with ten trees is saved and loaded
- **THEN** each tree has the shape it had

#### Scenario: A bench looks at the road
- **WHEN** a bench has a road on its +y side only
- **THEN** it is drawn facing +y

### Requirement: Paving, hedges and beds join
Paving, hedge and flower bed SHALL each draw one of 16 shapes, by which of their four edge neighbours hold the same kind. For paving, a road and the town center's footprint SHALL count as neighbours too. Placing or removing a piece SHALL redraw the neighbours.

#### Scenario: A hedge goes round a corner
- **WHEN** a hedge has hedges at -x and +y only
- **THEN** it draws the shape for these two

#### Scenario: Paving meets the road
- **WHEN** paving has a road at +x and grass on its other sides
- **THEN** it draws its edge on the three other sides only

### Requirement: Roads beside paving show the carts' way
A road that touches paving, edge-on or at a corner, SHALL draw the cobbled surface that roads at the town center have. It MUST NOT draw an arm into paving. Under a road tile with paving at an edge, the paving SHALL be drawn too, in the shape that joins the paving beside it, with the road over it.

#### Scenario: A road through a square
- **WHEN** a straight road runs through a square with paving on both sides
- **THEN** its tiles are cobbled and have arms along the road only

#### Scenario: A road that ends at paving
- **WHEN** a road ends beside paving
- **THEN** its last tile has no arm towards the paving

#### Scenario: No grass between road and paving
- **WHEN** a straight road has paving on both sides
- **THEN** paving is drawn under its tiles without an edge towards either side

### Requirement: Decorations follow the season and the night
In winter each piece SHALL show its winter picture, while winter's art is on the map, and otherwise its summer picture. The art SHALL be loaded and let go with the snow art. At dusk and at night each lamp SHALL light the ground around it. The fountain's water SHALL run except in winter, with Reduce Motion and while the game is paused.

#### Scenario: Winter
- **WHEN** the season turns to winter
- **THEN** the trees are bare, the beds have berries, the paving is swept and the fountain is frozen

#### Scenario: Memory runs short
- **WHEN** a memory warning arrives in winter
- **THEN** the pieces show their summer pictures

#### Scenario: Lamps at night
- **WHEN** a lamp is drawn at midnight and at noon
- **THEN** it has light at midnight and none at noon

### Requirement: Many decorations stay in budget
The scene SHALL go over the decorations only when they, the view, the season or the roads and town center beside them change. Placing one MUST NOT redraw the ground. A piece SHALL be one node, with one more for a lamp's light.

#### Scenario: A busy town with a large garden
- **WHEN** a town with 500 decorations runs for 100 ticks with sites being built and the camera still
- **THEN** the scene goes over the decorations once

### Requirement: Decorations follow the culture
Tree, lamp, statue and fountain SHALL be drawn in the look of the world's culture, and in the northern look where that art is missing. Paving, hedge, flower bed and bench SHALL look the same in every culture.

#### Scenario: An East Asian avenue
- **WHEN** a tree and a hedge are drawn in an East Asian town
- **THEN** the tree is a cherry and the hedge is the northern one

### Requirement: The town enjoys its decorations
By day and at dusk, people SHALL stand at fountains and sit on benches: one for every 3 residents of the houses within 12 tiles, at most 4 at a fountain, 2 on a bench and 24 on screen. Each of them SHALL be one of the strollers of a house within 12 tiles of the piece, so the number of figures never grows: a house SHALL give at most one, and none while it has a single stroller out. Strollers SHALL walk over paving as over roads, except where a piece stands on it. Their places SHALL follow from the snapshot alone and MUST NOT change the simulation. They SHALL NOT be drawn at night or below zoom 0.5, and SHALL stand still with Reduce Motion.

#### Scenario: A fountain in a busy town
- **WHEN** a fountain with four houses of 6 residents within 12 tiles, each beside a road, is drawn at noon
- **THEN** 4 people stand around it, each on a place of their own, and 4 strollers walk instead of 8

#### Scenario: One from each house
- **WHEN** the only house near a fountain has 30 residents
- **THEN** 1 person stands at it, and 2 of the house's strollers walk

#### Scenario: Nobody lives near
- **WHEN** a bench has no residents within 12 tiles
- **THEN** nobody sits on it

#### Scenario: Across the square
- **WHEN** paving joins the road at a house by day, with a lamp on one of its tiles
- **THEN** the house's strollers may walk on the paving, and never on the lamp's tile

#### Scenario: Night
- **WHEN** the same town is drawn at midnight
- **THEN** nobody stands at the fountain or sits on a bench
