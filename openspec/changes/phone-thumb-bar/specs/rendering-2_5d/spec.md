## MODIFIED Requirements

### Requirement: Stocks row layout

The HUD's stocks row SHALL render one chip per good with non-zero stock OR non-zero capacity on the current island. Each chip MUST display the good's icon (loaded from `Icons.atlas`) and the integer count. Goods with both zero stock AND zero capacity MUST be omitted to keep the row uncluttered. On iPhone the stocks panel SHALL first show the shorter list of `platform-shells` / "The stocks panel shows what matters first", and this full list under All goods.

#### Scenario: Stocks row shows goods present on the island

- **WHEN** the current island has 12 wood and 4 planks in its stockpile
- **THEN** the HUD renders two chips: a wood chip with "12" and a planks chip with "4"

#### Scenario: Goods with zero stock and zero capacity are omitted

- **WHEN** an island has warehouses storing wood and planks but no capacity at all for food
- **THEN** the food chip is not rendered

#### Scenario: Goods icon uses nearest-neighbor interpolation

- **WHEN** a good icon is rendered at any scale
- **THEN** SwiftUI's `Image.interpolation(.none)` is applied so the pixel art stays crisp

### Requirement: Palette-armed buildings route through pending placement on iOS

On iOS, when the player taps a world tile with a build tool armed via the `BuildPaletteView`, the tap SHALL enter pending-placement mode for that building kind at the tapped tile (matching the long-press → menu → pick flow), EXCEPT when the armed tool is `.place(.road)` or `.demolish`. Road and demolish MUST continue to commit immediately on tap / drag (paint behavior). A drag with a non-road building armed MUST NOT paint buildings, and a drag pans the camera in that case. While a placement is pending, a drag pans the camera whatever tool is armed, unless it starts on the pending building on iPhone (`platform-shells` / Dragging a pending building), and pinch still zooms. On macOS, palette-armed taps MUST commit immediately on click for every kind, including non-road buildings.

The rule is the session flag `GameSession.confirmsBuildingPlacement`, on by default on iOS and off on macOS, so both behaviours are testable on either platform.

#### Scenario: Palette-armed building tap enters pending placement on iOS

- **WHEN** `selectedTool == .place(.house)` on iOS and the player taps tile `(3, 4)`
- **THEN** `pendingPlacement?.kind == .house` and `pendingPlacement?.anchor == TileCoordinate(x: 3, y: 4)` and no `.place` command is yet enqueued

#### Scenario: Palette-armed building drag does not paint on iOS

- **WHEN** `selectedTool == .place(.house)` on iOS and the player drags across tile `(3, 4)`
- **THEN** no `.place` command is enqueued

#### Scenario: Camera pans unless a tool paints tile by tile

- **WHEN** the armed tool is inspect or a non-road building on iOS, or a placement is pending
- **THEN** a one-finger drag pans the camera
- **WHEN** no placement is pending and the armed tool is road or demolish, or any place tool on macOS
- **THEN** the pan gesture is masked off so drag-to-paint reaches the scene

#### Scenario: Palette-armed building tap commits on click on macOS

- **WHEN** `selectedTool == .place(.house)` on macOS and the player clicks tile `(3, 4)`
- **THEN** a `.place(.house, at: TileCoordinate(x: 3, y: 4))` command is enqueued and `pendingPlacement == nil`

#### Scenario: Palette-armed road tap or drag paints immediately on iOS

- **WHEN** `selectedTool == .place(.road)` on iOS and the player taps tile `(3, 4)`
- **THEN** a `.place(.road, at: TileCoordinate(x: 3, y: 4))` command is enqueued and `pendingPlacement == nil`

### Requirement: First-run coach mark for touch placement

CityUI on iOS SHALL show a one-time coach mark on first launch: "Tap Build and pick a house." on iPhone, and "Long-press a tile to build" on iPad. It MUST NOT cover the build controls: it sits above the thumb bar on iPhone and above the dock on iPad. On iPhone, opening the build tray SHALL also dismiss it. The coach mark MUST be dismissable and MUST NOT show again once dismissed. State persists via `UserDefaults` under a stable key. The coach mark MUST NOT show on macOS.

#### Scenario: First-run coach mark shows once and is dismissable

- **WHEN** the player launches the app on iOS for the first time with no stored coach-mark flag
- **THEN** the coach-mark overlay is presented and tapping its dismiss control sets the stored flag to `true`

#### Scenario: Coach mark does not show after dismissal flag is set

- **WHEN** the player launches the app on iOS with the stored coach-mark flag set to `true`
- **THEN** the coach-mark overlay is not presented

#### Scenario: The hint is whole at any text size

- **WHEN** the coach mark shows at an accessibility text size on an iPhone 375 points wide
- **THEN** its sentence wraps to as many lines as it needs, and its dismiss button stands below it, at least 44 points tall and with its whole title

#### Scenario: The coach mark leaves the build controls free

- **WHEN** the coach mark shows on an iPhone or an iPad
- **THEN** it sits above the thumb bar or the dock and covers none of its buttons

#### Scenario: Opening the build tray dismisses the coach mark on iPhone

- **WHEN** the coach mark shows on an iPhone and the player opens the build tray
- **THEN** the build tray is open, the coach mark is gone and the stored flag is `true`

#### Scenario: The coach mark leaves the build controls free

- **WHEN** the coach mark shows on a 375 by 667 or 402 by 874 point phone
- **THEN** it sits above the build controls and overlaps none of them

## ADDED Requirements

### Requirement: The map glides after a swipe
On iPhone, when a finger that pans the map lifts at 100 points per second or more, the map SHALL glide on in the same direction and slow down exponentially, travelling the release speed times 0.2 seconds. Speeds above 2,000 points per second SHALL count as 2,000. The glide SHALL end at the camera's limits without a bounce. With Reduce Motion on the map SHALL NOT glide.

#### Scenario: A swipe glides
- **WHEN** a pan ends at 1,000 points per second
- **THEN** the map travels 200 points further, and most of it in the first half of the glide

#### Scenario: A fast swipe is capped
- **WHEN** a pan ends at 5,000 points per second
- **THEN** the map travels 400 points further

#### Scenario: A slow release stands still
- **WHEN** a pan ends at 80 points per second
- **THEN** the map does not glide

#### Scenario: Reduce Motion stops the glide
- **WHEN** Reduce Motion is on and a pan ends at 1,000 points per second
- **THEN** the map does not glide

### Requirement: Only a one-finger pan glides
A pinch, a two-finger drag and a road or Demolish drag SHALL NOT start a glide. A minimap tap, a placement that moves the map and a selection that moves the map SHALL replace a running glide.

#### Scenario: A pinch leaves no glide
- **WHEN** a pinch ends while its fingers still move
- **THEN** the map does not glide

#### Scenario: A road drag leaves no glide
- **WHEN** a road drag ends at 1,000 points per second
- **THEN** the map does not glide

### Requirement: A touch stops the glide
A touch on the map during a glide SHALL stop the map in the same frame. That touch MUST NOT select a tile, move a ghost, place, demolish or open the tile menu; it can pan. The next touch SHALL act as usual.

#### Scenario: The stopping touch does nothing else
- **WHEN** the map glides with the house tool armed and the player taps the map
- **THEN** the map stops, no placement is pending and nothing is selected

#### Scenario: The next tap counts
- **WHEN** the player taps the map again after stopping a glide
- **THEN** the tap acts on the tile under it
