## MODIFIED Requirements

### Requirement: Forestry in the inspector and while placing

The inspector's key lines for a lumberjack hut SHALL include "Trees in reach: N" after its "Road:" line, and for a forester "Open grass in reach: N", with N taken from the snapshot. While a lumberjack hut or a forester is armed for placement and has a candidate anchor, the tool strip hint SHALL end with the count that site would reach: " · 9 trees in reach" for a hut and " · 12 open grass in reach" for a forester. After its count a lumberjack hut's card SHALL say what keeps it in trees: that a forester plants there, or, with no tree in reach, that it waits for the forester's next tree; how long its trees last without a forester, or with one that has no room there, at the cycle time in the game data; or that felled trees grow back there. A forester's card with open grass in reach SHALL say how often it plants, and how often in winter while the calendar is active, from the game data.

#### Scenario: Hut key lines show trees in reach
- **WHEN** the player selects a lumberjack hut whose snapshot count is 7
- **THEN** its key lines start with "State:", "Road:" and "Trees in reach: 7"

#### Scenario: Forester key lines show open grass
- **WHEN** the player selects a forester whose snapshot count is 12
- **THEN** its key lines include "Open grass in reach: 12"

#### Scenario: Tool strip hint shows trees at the candidate site
- **WHEN** a lumberjack hut is armed on a touch device and its candidate anchor would reach 9 trees
- **THEN** the tool strip hint reads "Tap or drag to place lumberjack · 9 trees in reach"

#### Scenario: Tool strip hint without a candidate site
- **WHEN** a forester is armed on the Mac and has no candidate anchor yet
- **THEN** the tool strip hint has no count

#### Scenario: A hut's card says how long its trees last
- **WHEN** a hut with 9 trees in reach and no forester is selected
- **THEN** its card reads "Lasts 1:12 without a forester"

#### Scenario: A hut's card says that a forester plants there
- **WHEN** a hut with trees in reach that a forester plants for is selected
- **THEN** its card reads "A forester plants here"

#### Scenario: A bare hut's card waits for the forester's next tree
- **WHEN** a hut with no tree in reach is selected, and a forester can grow one there
- **THEN** its card reads "Waits for the forester's next tree"

#### Scenario: A forester without room is told on the hut's card
- **WHEN** a hut with 4 trees in reach has only a forester without room there
- **THEN** its card reads "Lasts 0:32: the forester has no room here"

#### Scenario: A hut in an old forest says that trees grow back
- **WHEN** a hut without a forester stands on an island where felled trees grow back
- **THEN** its card reads "Felled trees grow back here"

#### Scenario: A forester's card says how fast it plants
- **WHEN** a forester with open grass in reach is selected while the calendar is active
- **THEN** its card reads "Plants a tree every 6 s, every 12 s in winter"

### Requirement: Count capsule over the ghost

While a lumberjack hut, forester or mine ghost stands where it could be placed, the HUD SHALL show a capsule centred just above the ghost's roof, moving with it: "N trees in reach" for a hut, with what keeps it in trees on a second line where its card would say it, "N open grass in reach" for a forester, and "Mine site: N rock tiles" for a mine, with N the mountain tiles under its plot. A hut's or forester's capsule SHALL be neutral glass at 5 or more, amber at 1 to 4, and red at 0, except that a hut a forester would plant for stays neutral; it warns and never blocks placement. Its type SHALL be 13 points on touch devices, 12 points on the Mac and 24 points on Apple TV. On iOS, while the placement HUD shows, the capsule SHALL stay a gap above the HUD's upper nudge arrows at any zoom. It SHALL keep clear of the arrows where they are drawn, also while quick taps hold them away from the ghost; it then waits at the top of the screen rather than going under them. The capsule SHALL stay whole on screen, clear of the top bar, the minimap and the bars at the bottom: it shifts rather than shrinks its text, and goes under the ghost and the HUD's buttons when there is no room above. The capsule SHALL NOT show for a ghost that could not be placed there, nor for a selected building, whose count the inspector shows.

#### Scenario: Nudging under held arrows
- **WHEN** the player nudges a ghost by quick taps and the arrows hold their place
- **THEN** the capsule follows the ghost without covering an arrow, and moves one way only until the arrows move to the ghost

#### Scenario: Enough trees reads neutral
- **WHEN** a lumberjack hut ghost could be placed where 18 trees are in reach
- **THEN** the capsule reads "18 trees in reach", with "Lasts 2:24 without a forester" under it, in the neutral tone

#### Scenario: Few trees read amber
- **WHEN** the ghost's site has 3 trees in reach
- **THEN** the capsule's first line reads "3 trees in reach", in the amber tone

#### Scenario: No trees read red
- **WHEN** the ghost's site has no trees in reach
- **THEN** the capsule reads "No trees in reach" in the red tone, and the ghost may still be placed

#### Scenario: Mine site count
- **WHEN** a mine ghost stands on a valid plot with 4 rock tiles
- **THEN** the capsule reads "Mine site: 4 rock tiles"

#### Scenario: The capsule clears the nudge arrows
- **WHEN** a hut is pending placement on an iPhone at zoom 0.5
- **THEN** the capsule's bottom lies above the top of the north-east and north-west arrows

#### Scenario: The capsule stays on screen with its building at an edge
- **WHEN** a forester is placed near the right edge of an iPhone SE
- **THEN** the capsule moves left until its whole text is on screen

#### Scenario: No room above the ghost
- **WHEN** the ghost stands just under the top bar
- **THEN** the capsule sits under the ghost and the HUD's buttons

#### Scenario: Apple TV type size
- **WHEN** the capsule shows on Apple TV
- **THEN** its text is 24 points

#### Scenario: The capsule says how long the trees last
- **WHEN** a hut ghost could be placed where 11 trees are in reach and no forester
- **THEN** the capsule reads "11 trees in reach" and "Lasts 1:28 without a forester"

#### Scenario: The capsule says that a forester plants there
- **WHEN** a hut ghost could be placed where a forester would plant for it
- **THEN** the capsule says "A forester plants here" under the count, in the neutral tone
