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

### Requirement: First-run coach mark for touch placement

CityUI on iOS SHALL show a one-time coach mark on first launch: "Tap Build and pick a house." above the thumb bar on iPhone, and "Long-press a tile to build" on iPad. On iPhone, tapping Build SHALL also dismiss it. The coach mark MUST be dismissable and MUST NOT show again once dismissed. State persists via `UserDefaults` under a stable key. The coach mark MUST NOT show on macOS.

#### Scenario: First-run coach mark shows once and is dismissable

- **WHEN** the player launches the app on iOS for the first time with no stored coach-mark flag
- **THEN** the coach-mark overlay is presented and tapping its dismiss control sets the stored flag to `true`

#### Scenario: Coach mark does not show after dismissal flag is set

- **WHEN** the player launches the app on iOS with the stored coach-mark flag set to `true`
- **THEN** the coach-mark overlay is not presented

#### Scenario: Tapping Build dismisses the coach mark on iPhone

- **WHEN** the coach mark shows on an iPhone and the player taps Build
- **THEN** the build tray opens, the coach mark is gone and the stored flag is `true`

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
