## Why

Up to eight workshop loops play at once, two of each sound, each at its own volume. Their power adds: eight close to the listener come out 9 dB above one, and 4 dB above the music. Workshops are meant to sit under it.

## What Changes

- Each building loop plays quieter the more loops arrive with it, at the cube root of their number. Eight come out 3 dB above one, and under the music.
- A loop counts by how much of it arrives: one far from the camera barely counts.
- One workshop alone plays as before.
- Loops already playing glide to their new level when one joins or leaves.

## Capabilities

### Modified Capabilities

- `audio-playback`: building loops share a level.

## Impact

- `Packages/CityAudio`: `LoopMix` (new), `EntityLoopMixer`, `PlayerVoice`, `EngineCuePlayer`.
- No bindings, audio files or settings change.
