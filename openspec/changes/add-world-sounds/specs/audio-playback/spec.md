## ADDED Requirements

### Requirement: A burning building crackles

While a building near the camera burns, one crackle loop SHALL play, however many buildings burn. It SHALL be at full volume within 8 tiles of the camera's centre and silent beyond 24, and it SHALL fade out when no fire is left in earshot.

#### Scenario: Six fires sound like one
- **WHEN** six buildings burn beside the camera
- **THEN** one crackle loop plays, no louder than for one fire

#### Scenario: The fire goes out
- **WHEN** the last burning building near the camera is put out or burns down
- **THEN** the crackle fades out

### Requirement: Animals call now and then

While the player's sheep, cows or hens are drawn near the camera, they SHALL call now and then. Only one call SHALL sound at a time, any two calls MUST be at least 6 seconds apart and two calls of one kind at least 20 seconds, in real time. There SHALL be no calls at night or in winter.

#### Scenario: A large herd is no louder
- **WHEN** thirty animals graze beside the camera for a minute
- **THEN** at most ten calls are heard, one at a time

#### Scenario: Hens need their yard in view
- **WHEN** the camera is too far out to draw hens
- **THEN** no hen clucks

### Requirement: The plaza murmurs

While residents of the player's town are drawn on a plaza near the camera, one murmur loop SHALL play, louder with more of them. In the festival's first season a festival loop SHALL take its place, and a cheer SHALL sound once when the festival is held. Rivals' plazas MUST be silent.

#### Scenario: Two full plazas
- **WHEN** two full plazas are on screen
- **THEN** one murmur loop plays

#### Scenario: The festival is held
- **WHEN** the festival's orders are filled
- **THEN** a cheer sounds once and the festival loop replaces the murmur

### Requirement: Town sounds sit under the music

A crackle, murmur or festival loop SHALL be quieter than the music, and an animal call or cheer SHALL NOT start while a sound that ducks the music plays. While the game stands still, the loops SHALL fade out and no call or cheer SHALL start.

#### Scenario: Pausing quiets the town
- **WHEN** the game is paused beside a burning house
- **THEN** the crackle fades out
