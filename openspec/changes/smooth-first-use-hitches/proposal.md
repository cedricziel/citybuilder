## Why

A large coastal town drops a frame every 8 to 15 s by day: each fish jump lists all the open water in view. A frame also drops the first time a building look gets a status icon, while its texture is read back to find the roof; a first fire on that look drops one the same way.

## What Changes

- A fish jump tries up to 200 random visible tiles and is skipped when none qualifies.
- A roof line is measured off the main thread. A status icon appears once it is known, and so do a fire's flames, glow and smoke; the soot shows at once.

## Impact

`CityRender2D` only. Fish jump from other tiles than before. A first icon or fire on a building look appears a few frames later.
