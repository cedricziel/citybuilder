## ADDED Requirements

### Requirement: The road notice shows the gap
The card of a building of the player's whose problem is no road, no route to storage or no road to the town center SHALL have a "Show me" button under the notice, at least 44 points tall. Tapping it SHALL close the card and open the gap view.

#### Scenario: The card leads to the gap
- **WHEN** the player taps "Show me" on a sawmill whose road is 2 tiles short of the town center's road
- **THEN** the card closes and the gap view shows 2 ghosts

#### Scenario: Other problems have no such button
- **WHEN** a sawmill's problem is that it waits for wood
- **THEN** its card has no "Show me" button

### Requirement: The gap view is seen over everything
The gap view SHALL light the road network to reach, mark the building's own road, and show each missing tile as a ghost with a dashed edge, above trees, buildings, the night and the snow. The camera SHALL move so that all missing tiles and both road ends lie between the top bar and the placement bar, over 0.35 seconds, or at once with Reduce Motion.

#### Scenario: The gap clears the bars
- **WHEN** the gap view opens on a 402 × 874 screen for a gap behind a watchtower
- **THEN** every ghost lies below the top bar and above the placement bar, and is drawn over the watchtower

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
With too little money, confirm SHALL look disabled and the reason SHALL read "Not enough money". Without a free way, the bar SHALL read "No free way" and "Clear a tile between the two roads", with confirm disabled. When the gap changes while the view is open, the view SHALL update, and it SHALL leave when the gap is closed.

#### Scenario: Too little money for the gap
- **WHEN** 12 tiles are missing and the player has $20
- **THEN** the bar reads "12 tiles missing", "$60" and "Not enough money", and confirm builds nothing

#### Scenario: Something is built in the way
- **WHEN** a missing tile is occupied while the view is open
- **THEN** the view shows the next shortest link, or "No free way"
