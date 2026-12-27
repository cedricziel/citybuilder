# Hear what you see

## Why

Workshop sounds came from a distance in tiles to the camera's middle tile. Zoom was ignored, the
eight nearest loops always played, and the position moved once a second in whole tiles. What the
player saw and what they heard did not match (#871).

## What Changes

- A workshop's level and side follow where the camera shows it, at any zoom.
- Zoomed out, single workshops fade away and nature stays. Close in, nature steps back a little.
- The harbour bed follows the same rule.
- The view reaches the audio layer up to ten times a second, when it changed.
- The environment node and the two spatial distance settings are removed. The spatial audio
  setting now turns left and right placing on or off.

- Zoomed out over a working town, one soft murmur takes the workshops' place.

## Capabilities

- `audio-playback`
- `rendering-2_5d`
