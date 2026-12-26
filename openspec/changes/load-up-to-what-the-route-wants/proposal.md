## Why

A route that buys 20 at a rival port and unloads 20 at home buys another 20 every round, even while home takes nothing: an unload is done once one unit moved, and a purchase ignores what is on board. In a playtest the ship's load grew to 100, all paid for (#699).

## What Changes

A load fills the ship up to what the route wants on board. When nothing is missing, the action is done at once, so the ship does not wait at the port. An unload of a good the ship has none of is done at once too; before, the ship waited out the dock timeout. Home routes keep their own rule.

## Capabilities

### New Capabilities
- (none)

### Modified Capabilities
- `sea-transport`: what a load takes.
- `rival-trade`: what a purchase takes.

## Impact

CityCore only (`Systems/ShipTick.swift`). No new saved state. A ship that already carries more than its route wants buys nothing until it has unloaded.
