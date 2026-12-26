## ADDED Requirements

### Requirement: The road notice shows the gap
The card of every building of the player's with a road problem, whatever its kind, SHALL have a "Show me" button under the notice, at least 44 points tall. Tapping it SHALL close the card and open the gap view.

#### Scenario: The card leads to the gap
- **WHEN** the player taps "Show me" on a sawmill whose road is 2 tiles short of the town center's road
- **THEN** the card closes and the gap view shows 2 ghosts

#### Scenario: Every building with a road problem has the button
- **WHEN** a port, a warehouse, a house, a fire watch or a building site of the player's has no road
- **THEN** its card has the "Show me" button

#### Scenario: A port cut off from the town has the button
- **WHEN** a port's road doesn't reach the town center's road on the same island
- **THEN** its card shows the road notice and the "Show me" button

#### Scenario: Nothing to link to
- **WHEN** a port without a road is the player's only building on a colony island
- **THEN** its card shows "No road: connect it to a road" and no button

#### Scenario: Other problems have no such button
- **WHEN** a sawmill's problem is that it waits for wood
- **THEN** its card has no "Show me" button

### Requirement: The gap view is seen over everything
The gap view SHALL light the road network to reach, mark the building's own road, and show each missing tile as a ghost with a dashed edge, above trees and buildings. Night and snow MUST NOT dim ghosts, light or edge. The camera SHALL move so that all missing tiles and both road ends lie between the top bar and the placement bar where they fit at the smallest zoom, else so that the building's end of the gap does, over 0.35 seconds, or at once with Reduce Motion.

#### Scenario: The gap clears the bars
- **WHEN** the gap view opens on a 402 × 874 screen for a gap behind a watchtower
- **THEN** every ghost lies below the top bar and above the placement bar, and is drawn over the watchtower

#### Scenario: A way too wide for the screen is shown from the building's end
- **WHEN** the gap view opens on a 375 × 667 screen for a way that does not fit at the smallest zoom
- **THEN** the camera stands at the smallest zoom with the building's end of the gap between the top bar and the placement bar

#### Scenario: The gap is readable on every ground
- **WHEN** the gap view opens on autumn grass, on snow by day, on snow at night and on sand
- **THEN** a ghost's edge has a contrast of at least 3 to 1 against the ground around it in each case

### Requirement: The gap view builds the missing road
The gap view SHALL use the placement bar, or the placement controls of a device without one, and SHALL name the number of missing tiles, their price and where they lead. Confirm SHALL build all of them as one undo step and leave the view. Cancel SHALL leave it and build nothing. VoiceOver SHALL read number, target and price as one element with Build and Cancel actions. No text SHALL be cut off in English or German.

#### Scenario: One tap closes the gap
- **WHEN** the bar reads "2 tiles missing", "$10" and "to the town center", and the player confirms
- **THEN** 2 road tiles are built for $10 and the undo pill reads "Road built · 2 tiles · $10"

#### Scenario: One undo takes the link back
- **WHEN** the player taps Undo after that
- **THEN** both tiles are gone and the $10 are back

#### Scenario: Cancel changes nothing
- **WHEN** the player cancels the gap view
- **THEN** no tile is built, no money is spent and the ghosts are gone

### Requirement: The gap view says when it cannot build
With too little money, confirm SHALL look disabled and the reason SHALL read "Not enough money". When the way is closed, each blocked tile SHALL show a red ghost with a cross, the bar SHALL name the first one's reason ("Tile occupied", "Can't build on water"), and confirm SHALL look disabled. When the gap changes while the view is open, the view SHALL update, and it SHALL leave when the gap is closed.

#### Scenario: Too little money for the gap
- **WHEN** 12 tiles are missing and the player has $20
- **THEN** the bar reads "12 tiles missing", "$60" and "Not enough money", and confirm builds nothing

#### Scenario: Something is built in the way
- **WHEN** a missing tile is occupied while the view is open
- **THEN** the view shows the next shortest link, or what blocks the way

#### Scenario: A house blocks the way
- **WHEN** every way between the two roads is closed and the shortest crosses a house
- **THEN** the house's tile shows a red ghost with a cross, the bar reads "Tile occupied", and confirm builds nothing

#### Scenario: Water blocks the way
- **WHEN** the shortest way crosses water
- **THEN** the bar reads "Can't build on water"

### Requirement: A card says what stops the building first

The inspector card SHALL say what stops the building right under its title and meters, with "Show me" for a road notice, then what a waiting site misses and what helps, then the rest of the card. No text SHALL be cut off on a 375-point phone in English or German.

#### Scenario: A waiting site has no road
- **WHEN** the card of a building site that waits for materials and has no road is open
- **THEN** the road notice and "Show me" come before the waiting lines, the help and the button to the market

#### Scenario: A house with beer has no road
- **WHEN** the card of a citizens' house with beer and no road is open
- **THEN** the road notice and "Show me" come before the needs and the beer line
