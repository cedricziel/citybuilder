## ADDED Requirements

### Requirement: Ship sounds

The player's ships SHALL sound. A ship bound for a port that docks SHALL ring its bell, also when it docks and leaves between two snapshots. While a player ship sails near the camera, one loop of water and rigging SHALL play for the whole fleet. Rivals' ships MUST be silent, and so MUST the first snapshot of a game.

#### Scenario: A docking ship rings
- **WHEN** a ship sails into port beside the camera
- **THEN** its bell rings once

#### Scenario: A loaded game is quiet
- **WHEN** a save with a ship already in port is loaded
- **THEN** no ship one-shot plays for it

### Requirement: A real wait sounds its cargo and departure

A ship that waited in port over 3 seconds of play SHALL sound its cargo when the cargo changes and its sail when it leaves; a quicker call SHALL ring the bell only. The simulation loads the last goods and departs in one tick: the sail SHALL then follow once the cargo sound ends.

#### Scenario: A quick call rings the bell only
- **WHEN** a ship docks, moves its cargo and leaves within 3 seconds
- **THEN** the bell rings and neither the cargo nor the sail sounds

#### Scenario: A long wait sounds its cargo and its departure
- **WHEN** a ship waits in port for 10 seconds, loads and leaves
- **THEN** the cargo sounds as it loads and the sail as it leaves

#### Scenario: The sail follows the winch
- **WHEN** a ship that waited 10 seconds loads and leaves in the same tick
- **THEN** the cargo sounds, and the sail once the cargo sound has ended

### Requirement: A busy harbour stays calm

Ship one-shots SHALL be limited in real time, so that game speed does not change the limits: the bell at most every 12 seconds and every 45 seconds per port, cargo and sail every 8 seconds each, and any two ship one-shots at least 3 seconds apart, except a sail that follows its own ship's cargo. A held sound SHALL be dropped, not queued. A ship sound SHALL be at full volume within 8 tiles of the camera's centre and silent beyond 24, and one out of earshot MUST NOT count against a limit.

#### Scenario: Two ships dock together
- **WHEN** two ships dock at two ports within 3 seconds of each other
- **THEN** one bell rings

#### Scenario: A far ship does not use up the limit
- **WHEN** a ship docks 30 tiles from the camera and another docks beside it a second later
- **THEN** the second ship's bell rings

### Requirement: Ship sounds make way for alarms

While a sound that ducks the music plays, such as the fire alarm or the game-over bells, a ship one-shot SHALL NOT start, and one already playing SHALL fade out. Frequent small sounds, such as goods and coins, MUST NOT hold a ship sound back.

#### Scenario: A bell does not land on the fire alarm
- **WHEN** a ship docks while the fire alarm plays
- **THEN** no ship bell rings

### Requirement: Ship sounds stop with the game

While the game stands still, no ship one-shot SHALL start, and the fleet loop SHALL fade out. CityAudio is not told of a pause: the game stands still when no snapshot has arrived for 0.35 seconds of its audio clock, in which one late firing counts as 0.1 seconds, so a stalled main thread is not a pause.

#### Scenario: Pausing quiets the fleet
- **WHEN** the game is paused while a ship sails beside the camera
- **THEN** the water loop fades out and no ship one-shot plays

### Requirement: Workshop loops stop with the game

While the game stands still, the building loops SHALL fade out, and they SHALL come back when it moves again. Music and the ambient beds SHALL keep playing.

#### Scenario: Pausing quiets the workshops
- **WHEN** the game is paused while a sawmill's loop plays, and resumed
- **THEN** the loop fades out, and plays again after the resume

## MODIFIED Requirements

### Requirement: Every bound key is a real event

Every key in the shipped `bindings.json` SHALL name a `WorldEvent` case as `AudioCoordinator` reports it, start with `ui.` for an interface sound, or start with `ship.` for a ship sound.

#### Scenario: Bound keys are event names
- **WHEN** the shipped bindings are loaded
- **THEN** each key is a case key the coordinator produces for some event, an interface sound name or a ship sound name
