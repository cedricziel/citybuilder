## Why

A tap on Continue swapped the title for the game at once, and the map then stayed black while its art loaded (#879).

## What Changes

- The game mounts under the title, which leaves once the map's first frame is drawn, or after about 10 s.
- Until then the game does not tick, take input or make a sound.

## Impact

`CityUI`, `CityRender2D` and the three app shells. No new screen or animation.
