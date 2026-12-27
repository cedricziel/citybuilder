## ADDED Requirements

### Requirement: The title stays until the map is drawn
Opening a game from the title screen SHALL keep the title on screen until the map has drawn its first frame, or for 3 s from when the game's view mounts. Until the title leaves, the game SHALL not tick, take touches, keys or controller input, be read by VoiceOver or start its sound, and title buttons SHALL do nothing.

#### Scenario: A town is opened
- **WHEN** the player continues a town, starts a new game or starts a chapter
- **THEN** the title stays until the map is drawn, and no black screen shows between

#### Scenario: A second tap
- **WHEN** the player taps a title button while the game opens
- **THEN** nothing happens

#### Scenario: The map never draws
- **WHEN** no first frame is drawn
- **THEN** the game is revealed after 3 s

#### Scenario: A town fails to load
- **WHEN** the save cannot be loaded
- **THEN** the title stays and shows the error

#### Scenario: A town is opened from a sheet
- **WHEN** a sheet over the title closes because a game is opening
- **THEN** the title still shows its picture of the town, which stood still while covered
