## ADDED Requirements

### Requirement: Esc steps back on the Mac

On the Mac, Esc SHALL close the topmost open thing, one per press. In a sheet, Esc SHALL close the sheet; in the pause menu it SHALL resume the game. In the game window with no sheet open, Esc SHALL, in this order: close a full-screen panel over the map, such as an overview, cancel a pending placement and disarm its tool, close the open build drawer, disarm the armed tool, leave route mode, close the order board, close the town market, fold the inspector's details, and clear the selection. With nothing open, Esc SHALL pause the game, which opens the pause menu. Holding Esc SHALL step back once, not once per key repeat. On the title screen, Esc SHALL close the open sheet.

#### Scenario: Esc closes the overview first
- **WHEN** the overview is open, the Town drawer is open, and the player presses Esc
- **THEN** the overview closes and the drawer stays open

#### Scenario: Esc closes the drawer before the tool
- **WHEN** the road tool is armed, the Town drawer is open, and the player presses Esc twice
- **THEN** the first press closes the drawer with the road tool still armed, and the second disarms it

#### Scenario: Esc leaves route mode
- **WHEN** the player is in route mode and presses Esc
- **THEN** route mode ends

#### Scenario: One Esc closes one thing wherever the focus is
- **WHEN** the town market is open, the Town drawer is open, the keyboard focus is off the map, and the player presses Esc
- **THEN** the drawer closes and the market stays open

#### Scenario: Esc folds the market before closing the inspector
- **WHEN** the town market is open over the town center and the player presses Esc twice
- **THEN** the first press closes the market and the second clears the selection

#### Scenario: Esc on an idle map pauses
- **WHEN** nothing is open or armed and the player presses Esc
- **THEN** the game is paused

### Requirement: Mac trackpad and mouse camera

On the Mac, over the map, a scroll with precise deltas (a trackpad, or a Magic Mouse's touch surface) SHALL pan the camera as a drag of the same distance would, including the scroll's momentum, in the direction the system scroll setting gives. A pinch SHALL zoom around the cursor, and a line-based mouse scroll wheel SHALL zoom around the cursor, in when the wheel turns away from the player. Zooming around the cursor SHALL keep the point under the cursor in place and SHALL stay within the camera's zoom limits. A right-drag or a middle-drag SHALL pan the camera like a left-drag. A scroll or pinch over the HUD, a pill or a list SHALL stay with the HUD, and the events of one gesture, its momentum included, SHALL keep the target found when it began. Left-click and left-drag SHALL select, place and pan as before. iOS and Apple TV SHALL keep their gestures.

#### Scenario: Trackpad scroll pans
- **WHEN** a trackpad scroll arrives with deltas (30, -12)
- **THEN** the camera pans as a drag of (30, -12) would

#### Scenario: Mouse wheel zooms in
- **WHEN** a mouse wheel turns one notch away from the player
- **THEN** the camera zooms in by a factor of 1.1

#### Scenario: Zoom keeps the point under the cursor
- **WHEN** the camera zooms by 2 around a cursor 200 points right of and 100 points above the view's center
- **THEN** the map point under the cursor is the same before and after

#### Scenario: Zoom stops at the limit
- **WHEN** the camera is at its maximum zoom and zooms in around the cursor
- **THEN** neither the zoom nor the camera center changes

#### Scenario: Scrolling over the HUD leaves the map alone
- **WHEN** a scroll lands on a HUD view rather than on the map's SpriteKit view
- **THEN** the map does not take it

#### Scenario: Momentum keeps the gesture's target
- **WHEN** a scroll gesture's later events and momentum arrive after it began
- **THEN** they continue the gesture, while a mouse-wheel notch with no phase starts afresh

#### Scenario: Right-drag pans
- **WHEN** the mouse moves (8, 5) with the right or middle button down
- **THEN** the camera pans as a drag of (8, 5) would

### Requirement: Mac keyboard camera

On the Mac game window, with no sheet open and no text field focused, the arrow keys and W, A, S and D SHALL pan the camera one tile width of the map per press at any zoom, toward the side the key names, repeating while held. `+` and `=` SHALL zoom in and `-` SHALL zoom out by the camera's zoom step.

#### Scenario: Left arrow pans left
- **WHEN** the player presses the left arrow or A at zoom 1
- **THEN** the camera pans as a drag of 64 points to the right would

#### Scenario: Plus zooms in
- **WHEN** the player presses `+` or `=`
- **THEN** the camera zooms in by the zoom step

### Requirement: Mac Game menu

The Mac menu bar SHALL have a Game menu while a game is open: Pause or Resume on Space, Speed 1×, 2× and 3× on ⌘1, ⌘2 and ⌘3, Zoom In on ⌘+ (⌘= as well) and Zoom Out on ⌘−. Choosing a speed SHALL resume a paused game. While a sheet is open, Pause SHALL be disabled so Space stays with the sheet. On the title screen the menu's items SHALL be disabled.

#### Scenario: Game menu shortcuts
- **WHEN** the Game menu is built
- **THEN** it lists Pause on Space, the speeds on ⌘1 to ⌘3, Zoom In on ⌘+ and Zoom Out on ⌘−

#### Scenario: Command-equals zooms in
- **WHEN** the player presses ⌘=
- **THEN** the camera zooms in by the zoom step

#### Scenario: Pause waits for the sheet
- **WHEN** a sheet is open over the game
- **THEN** Pause is disabled and the other Game menu items are not

#### Scenario: Space toggles pause
- **WHEN** the game runs and the player chooses Pause, then chooses it again
- **THEN** the game is paused, then running again

### Requirement: The build keys do not depend on the focus on the Mac

In the game window with no sheet open, the Mac's build keys (1, 2, 3, R and X) and the minimap key SHALL work wherever the keyboard focus is, after a click on the map as before it. A text field SHALL keep the keys typed into it. Holding a key SHALL press it once.

#### Scenario: The build keys work after a click on the map
- **WHEN** the player has clicked the map, so that the map's view has the focus, and presses R
- **THEN** the road tool is armed

#### Scenario: Typing does not build
- **WHEN** a text field has the focus and the player types 1
- **THEN** no build drawer opens

#### Scenario: No build keys without the rail

- **WHEN** a route is being planned and the player presses R, X or 1
- **THEN** no tool is armed and no build drawer opens
