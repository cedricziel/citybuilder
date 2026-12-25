# Proposal

## Why

A mis-placed building costs half its price to remove, and a mis-dragged road costs more than half. Playtests keep asking for Undo (#410).

## What Changes

- The player's last placement step, one building or one stretch of road, can be taken back for a few seconds. Money comes back in full and materials go back to the stores they came from.
- Two commands, `beginUndoStep` and `undoPlacement`, applied at tick boundaries.
- Saves hold neither the commands nor the offer. The save version stays at 12, so 0.2.15 still opens a town saved by a newer build.

Then the controls: a pill on iPhone and iPad, Edit > Undo on the Mac, and holding select on Apple TV.

## Capabilities

### Modified Capabilities

- `buildings-and-construction`: the last placement can be undone.
- `persistence-save-load`: saves leave the undo offer out.
- `platform-shells`: the pill on iPhone and iPad, and the Mac's Edit menu.
- `tv-remote-controls`: holding select undoes the last placement.

## Impact

`CityCore` (commands, `World`), `CityPersistence` (`SaveFile`), `CityUI` (the pill, the Edit menu, the Apple TV hold and label).
