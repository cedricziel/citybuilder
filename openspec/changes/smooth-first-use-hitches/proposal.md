## Why

A large coastal town drops a frame every 8 to 15 s by day: each fish jump lists all the open water in view. A frame also drops the first time a building look gets a status icon, while its texture is read back to find the roof; a first fire on that look drops one the same way.

## What Changes

- A fish jump tries up to 200 random visible tiles and is skipped when none qualifies.
- Roof lines and the ground tiles of the look strips ship with the game, made from the atlas sprites, so no texture is read back while drawing. A first read off the main thread crashed the renderer (#652).

## Impact

`CityRender2D` only. Fish jump from other tiles than before. Icons and fires appear at once. The bundle carries the ground tiles a second time.
