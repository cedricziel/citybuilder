## Why

A large coastal town drops a frame every 8 to 15 s by day: each fish jump lists all the open water in view. A frame also drops the first time a building look gets a status icon, while its texture is read back to find the roof.

## What Changes

- A fish jump tries up to 200 random visible tiles and is skipped when none qualifies.
- A status icon's roof line is measured off the main thread, and the icon appears once it is known.

## Impact

`CityRender2D` only. Fish jump from other tiles than before. A first icon on a building look appears a few frames later.
