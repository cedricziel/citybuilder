## Why

A fire, a herd and a full plaza are silent (#433, parts 2 and 3). The game draws all three, but only the alarm that opens a fire can be heard.

## What Changes

- Sounds rendered by `scripts/audio/sounds.py`: a crackle for a burning building, calls for sheep, cows and hens, a murmur for the plaza, and a festival crowd with a cheer.
- CityAudio works out what to play from the snapshot, plus the festival's `seasonalEventStarted` event. CityCore does not change.
- One voice per sound, however many buildings, so a burning or busy quarter does not get louder.

The work ships in two pull requests: the sounds and a listening page first, with nothing playing in the game, then playback once the takes are approved.

Not in this change: the separate cue for each seasonal event that #433 also asks for.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `audio-playback`: fire, animal and crowd sounds and their limits.

## Impact

- `scripts/audio/sounds.py`, `Resources/Audio` (new files and manifest entries).
- Later: CityAudio and `bindings.json`.
