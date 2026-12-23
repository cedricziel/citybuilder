## ADDED Requirements

### Requirement: New Game grows an island from the seed

In Sandbox mode a game with a Random or Custom seed SHALL ask for a generated map, Medium unless the player picked another size, and one with the Default seed SHALL use the classic map. In Scenario mode the game SHALL use the classic map whatever the seed. A request that `world-terrain` / Retries and classic fallback turns into the classic map SHALL start on that map, with no message.

#### Scenario: A random seed starts on a new island

- **WHEN** the player starts a Sandbox single-island game with custom seed 12
- **THEN** the committed world is a generated Medium single island with seed 12, and its terrain differs from the classic single island's

#### Scenario: The Default seed starts the classic map

- **WHEN** the player picks Single Island and the Default seed and starts
- **THEN** the committed world's terrain equals that of a new classic single-island game with seed 0

#### Scenario: Scenarios stay on the classic map

- **WHEN** the player starts First Harvest in Scenario mode with a random seed
- **THEN** the committed world uses the classic map

#### Scenario: A failed generation still starts a game

- **WHEN** every attempt for the chosen seed fails validation and the player starts
- **THEN** the game starts on the classic map of the chosen layout

### Requirement: New Game opens with a random seed

The New Game dialog SHALL open, and reset on cancel, with a random seed. When the app was launched with a `-uiTest…` flag it SHALL open and reset with the Default seed instead.

#### Scenario: The dialog opens with a random seed

- **WHEN** the New Game dialog opens, and again after it is cancelled
- **THEN** the seed mode is Random with a captured seed

#### Scenario: UI tests keep the classic map

- **WHEN** the app is launched with `-uiTestResetSaves` and the New Game dialog opens
- **THEN** the seed mode is Default

### Requirement: New Game offers map size and island count

In Sandbox mode with a Random or Custom seed the New Game dialog SHALL show a "Map size" menu picker under the layout picker, with Small, Medium and Large, Medium by default. With the Archipelago layout it SHALL also show an "Islands" menu picker with 3 to 7, 5 by default. Both SHALL be hidden with the Default seed and in Scenario mode, and keep their value while hidden. Every new line SHALL have a German translation.

#### Scenario: Map choice reaches the world

- **WHEN** the player picks Archipelago, Large and 6 islands with custom seed 12 and starts
- **THEN** the committed world is a generated archipelago with a 360-tile side, 6 islands and seed 12

#### Scenario: Pickers show only where they matter

- **WHEN** the dialog shows a random seed with Single Island, then with Archipelago, then the Default seed, then Scenario mode
- **THEN** it shows Map size alone, then Map size and Islands, then neither, then neither

#### Scenario: Map labels are translated

- **WHEN** the dialog is shown in German with Archipelago and a random seed
- **THEN** the pickers read "Kartengröße" with "Klein", "Mittel" and "Groß", and "Inseln"
