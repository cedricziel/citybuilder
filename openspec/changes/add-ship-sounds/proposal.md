## Why

Ships make no sound (#433, part 1). A player who sails hears nothing but coins when a ship trades with a rival.

## What Changes

- Four ship sounds, rendered by `scripts/audio/sounds.py`: a bell on docking, a winch and load while a ship waits in port, a sail when it leaves after a wait, and one water-and-rigging loop for ships sailing near the camera.
- CityAudio works out what a ship does by comparing snapshots. CityCore does not change.
- Limits by real time, distance from the camera and the game's alarms keep a busy harbour calm.
- While the game stands still, the fleet loop and the workshop loops fade out.

The work ships in two pull requests: the sounds and an audition first, with nothing playing in the game, then playback once the takes are approved.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `audio-playback`: ship sounds, their limits, and binding keys that start with `ship.`.

## Impact

- `scripts/audio/sounds.py`, `Resources/Audio` (new files and manifest entries).
- Later: CityAudio and `bindings.json`.
