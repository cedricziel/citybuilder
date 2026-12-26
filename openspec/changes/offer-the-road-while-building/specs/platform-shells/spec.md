## ADDED Requirements

### Requirement: The placement bar names a missing road
While a building that needs a road is pending and may be placed, the placement bar SHALL show an amber line when no road is beside it, or when the road beside it does not lead to what the building needs. The line SHALL go when the building stands beside a joined road. The check mark SHALL stay on. A refusal SHALL hide the line, and the line for missing materials SHALL stand below it. The line SHALL NOT be cut off in English or German.

#### Scenario: A farm away from the road
- **WHEN** a farm is pending on free grass 3 tiles from the town center's road
- **THEN** the bar reads "No road here yet. It won't work without one." and the check mark is on

#### Scenario: The line goes beside a joined road
- **WHEN** the player moves that farm so that it touches the town center's road
- **THEN** the line is gone and the check mark has not moved

#### Scenario: A road that leads nowhere
- **WHEN** a sawmill is pending beside 2 road tiles that touch no store's road
- **THEN** the bar reads "This road doesn't reach the town center."

#### Scenario: A road to the port is enough for a garden
- **WHEN** a hop garden is pending beside a road that joins a finished port and nothing else
- **THEN** the bar shows no road line

#### Scenario: A forester needs no road
- **WHEN** a forester is pending away from every road
- **THEN** the bar shows no road line

#### Scenario: Road and materials are both missing
- **WHEN** a farm is pending away from every road on an island short of 2 wood it may wait for
- **THEN** the bar shows the road line above "You can start. It waits for 2 wood"

### Requirement: The road line runs no road search
The road line SHALL be found from the tiles around the pending building and the road networks that touch the player's stores. It SHALL NOT search for a way, and SHALL be asked again only when the building's kind or place, the roads or the player's buildings change.

#### Scenario: Dragging a building searches no way
- **WHEN** the player drags a pending house over 40 tiles
- **THEN** the number of road gap searches has not changed

#### Scenario: Standing still asks once
- **WHEN** a pending house stays in its place for 100 ticks without a change to roads or buildings
- **THEN** its road access has been asked for once

### Requirement: The gap view opens after placing
On the iPhone layout, when a building the player confirmed in the placement bar stands on the map with a road problem, and a way that may be built and paid for exists, the gap view SHALL open by itself with the line "Next: its road" above its content. Confirm and Cancel SHALL do what they do in the view "Show me" opens. Cancel SHALL keep the building. Afterwards the build tray SHALL come back as after any placement.

#### Scenario: The road follows the farm
- **WHEN** the player confirms a farm 3 tiles from the town center's road and one tick runs
- **THEN** the bar reads "Next: its road", "3 tiles missing" and "$15", and one more confirm builds the 3 tiles

#### Scenario: The road can be refused
- **WHEN** the player cancels that view
- **THEN** the farm stands, no road is built, and the build tray is open again

#### Scenario: Placed while paused
- **WHEN** the player confirms a farm away from the road while the game is paused, and then resumes
- **THEN** the gap view opens after the first tick, and not before

#### Scenario: No way to offer
- **WHEN** every way to the placed building is blocked, or costs more than the player has
- **THEN** the gap view does not open

#### Scenario: Wide screens keep placing
- **WHEN** the player places a farm away from the road on an iPad in full screen, a Mac or an Apple TV
- **THEN** the gap view does not open, and the tool stays armed

### Requirement: A refused road is not offered again at once
After the player cancels a gap view that opened by itself, none SHALL open by itself until the build tray has been closed. The road line in the bar SHALL still show. "Show me" on a card SHALL NOT be affected.

#### Scenario: Three houses in a row
- **WHEN** the player cancels the view after the first house and places two more away from the road from the same open tray
- **THEN** no gap view opens for them, and each shows the road line before its check mark

#### Scenario: A new tray offers again
- **WHEN** the player closes the tray, opens it and places a house away from the road
- **THEN** the gap view opens

### Requirement: The tool strip names a missing road
On a device without the placement bar, the tool strip SHALL show the bar's road line under its hint while the armed building's site has a road problem. The site is one the player chose (pending ghost, pointer or Apple TV cursor), never the camera centre. While a building that needs a road is armed, the strip SHALL be as wide as the longest of the hint and both road lines, so the line changes only its height.

#### Scenario: The Mac says it under the pointer
- **WHEN** the farm is armed on a Mac and the pointer moves from beside the town center's road to 3 tiles away
- **THEN** the strip shows "No road here yet. It won't work without one." under its hint

#### Scenario: The strip keeps its width
- **WHEN** the armed farm's site is beside the town center's road, then without a road, then beside a road that leads nowhere
- **THEN** the strip is equally wide at all three, and no text is cut off

#### Scenario: An iPad before the first tap
- **WHEN** the farm is armed on an iPad, no ghost is placed and no pointer is over the map, while the tile at the camera's centre has no road
- **THEN** the strip says nothing about a road

### Requirement: An idle building without a road speaks up
When a building of the player's has had a road problem for 600 ticks and a way to close it can be shown, the session SHALL show a note card with the building's name, what the missing road stops, and "Show me", which opens the gap view. Farms SHALL come first, then the building that has waited longest. Each building SHALL be named at most once per session, and two such cards SHALL be at least 600 ticks apart. The card SHALL close by itself as the other note cards do.

#### Scenario: A farm left without a road
- **WHEN** a farm has stood without a road for 600 ticks, 3 tiles from the town center's road
- **THEN** a card reads "Farm stands idle" and "Without a road, its food never reaches the town.", and "Show me" opens the gap view with 3 tiles

#### Scenario: Food comes first
- **WHEN** a fire watch and, later, a farm have each stood without a road for 600 ticks before any card shows
- **THEN** the first card names the farm

#### Scenario: The road was built meanwhile
- **WHEN** a card waits behind a panel and the building gets its road
- **THEN** the card does not show

#### Scenario: The second idle building is named too
- **WHEN** the farm's card has closed and a sawmill still has no road 600 ticks later
- **THEN** a card names the sawmill

## MODIFIED Requirements

### Requirement: Building-problem hint
When a building of the player's has shown a status icon with the same problem, other than a road problem, for 100 ticks, the session SHALL show a banner titled "<Building> has a problem" with the problem text and "Tap it for details.", once no other banner shows. Each distinct problem text SHALL be named once per session. Road problems have their own note card.

#### Scenario: A standing problem names the building
- **WHEN** a sawmill has waited for wood for 100 ticks
- **THEN** the banner reads "Sawmill has a problem" with "Waiting for wood. Tap it for details."

#### Scenario: A problem that clears is not named
- **WHEN** the sawmill gets wood before 100 ticks pass
- **THEN** no problem banner shows

#### Scenario: A road problem raises no banner
- **WHEN** a farm with no road has stood for 100 ticks
- **THEN** no problem banner shows

#### Scenario: The problem banner skips a rival's building
- **WHEN** a rival's building has a status icon for 100 ticks
- **THEN** no problem banner shows

#### Scenario: Each problem is named once
- **WHEN** the banner has shown and expired
- **THEN** the same problem does not raise it again
