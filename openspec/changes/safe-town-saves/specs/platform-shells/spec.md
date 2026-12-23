# Spec Delta

## ADDED Requirements

### Requirement: A failed save on quitting is shown

When the save made by Quit to Title fails, the game SHALL stay open and ask whether to stay or quit anyway. The message SHALL say that play since the last save is lost. Stay MUST be the default choice.

#### Scenario: Staying after a failed save

- **WHEN** Quit to Title fails to save and the player chooses Stay
- **THEN** the game continues unchanged and the previous save is intact

#### Scenario: Quitting anyway

- **WHEN** Quit to Title fails to save and the player chooses Quit Anyway
- **THEN** the title screen opens and the previous save is intact

### Requirement: Closing the Mac window saves the town

The Mac app SHALL have one game window. Closing it SHALL quit the app after the town being played is saved.

#### Scenario: Closing the window

- **WHEN** the player closes the Mac window during a game
- **THEN** the app quits and Continue opens the town as it was at that moment
