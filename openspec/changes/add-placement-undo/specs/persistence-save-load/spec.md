# Spec Delta

## ADDED Requirements

### Requirement: Saves leave the undo offer out

A save MUST NOT hold the undo offer, `beginUndoStep` or `undoPlacement`, and SHALL keep the save version of a game without undo. A queued undo SHALL be done in the saved world, unless a queued command could overtake it. Saving SHALL leave the game in play unchanged.

#### Scenario: A save never holds the undo offer or its commands

- **WHEN** saves are written before a placement, with it queued, built, with its undo queued and undone
- **THEN** each has the keys and command names of a save without undo

#### Scenario: A queued undo is settled before the save

- **WHEN** a save is written with an undo queued and loaded
- **THEN** money, materials and buildings are as after the undo

#### Scenario: Saving at any moment neither loses nor doubles money or materials

- **WHEN** each of those saves is loaded and its queued placement applied
- **THEN** money and materials are those of the game in play, either before or after the undo

#### Scenario: A queued undo behind a demolish is not settled

- **WHEN** a demolish is queued before the undo and the game is saved
- **THEN** the loaded game pays back what the game in play does

#### Scenario: A loaded town has nothing to undo

- **WHEN** a town is saved just after a placement and loaded
- **THEN** there is no offer
