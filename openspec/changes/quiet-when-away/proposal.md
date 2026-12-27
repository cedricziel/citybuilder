## Why

Sound ran on after the app went to the background, and pausing the game stopped only the short effects while every workshop worked on (#870).

## What Changes

- Out of sight, the audio engine stops: the app in the background on iPhone, iPad and Apple TV, and the window hidden or minimised on the Mac. A Mac window that is merely not in front keeps its sound.
- On return the engine starts again, if it was running, with a half-second fade.
- A paused game fades the workshops out in half a second and back on resume. Music and nature play on.
- The player's volumes and mute apply throughout.

## Capabilities

### Modified Capabilities

- `audio-playback`: adds silence out of sight and quiet workshops while paused.

## Impact

`CityAudio`, one callback on `GameSession` in `CityUI`, and one line in each app shell.
