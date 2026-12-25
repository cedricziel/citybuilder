## ADDED Requirements

### Requirement: Rock rejection message

A placement rejected with `rockKeptForMines` SHALL say in player language that rock is kept for mines. The player SHALL see it before the building is placed: on touch devices as the reason beside the waiting building, and with a pointer or a remote in the tool strip while the preview is over rock, in place of the first-hour guide's warning.

#### Scenario: Rock message

- **WHEN** a placement is rejected with `rockKeptForMines`
- **THEN** the message reads "Rock is kept for mines", and in German "Fels ist für Minen reserviert"

#### Scenario: A waiting building names the rock

- **WHEN** a player on an iPhone positions a house on rock
- **THEN** the reason is shown before the house is confirmed

#### Scenario: The tool strip names the rock

- **WHEN** a house is armed on the Mac and the pointer is over rock
- **THEN** the tool strip's hint ends with the message, and over grass it does not
