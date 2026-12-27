## Why

Carriers and porters are sometimes drawn on top of a building (#866). A figure glides in a straight line to its new tile, so when it moved more than one tile between frames, or the next step cut a glide short, it crossed the corner through the buildings beside the road.

## What Changes

- A carrier, porter or watchman walks the road tiles between where it was and where it is.
- Its depth is that of the place each frame draws it at.

## Capabilities

### Modified Capabilities

- `rendering-2_5d`: how figures on the road move between tiles.

## Impact

CityRender2D only. No art, no data files, no saves, no simulation.
