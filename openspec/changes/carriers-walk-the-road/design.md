## Context

Paths run over road tiles outside every footprint, and a figure standing on one sorts correctly. At 2x and 3x the simulation runs two or three ticks between snapshots, so a figure's target jumps several tiles.

## Decisions

- **Follow the path.** The scene already has each walker's path and index, so it queues the tiles from the one last seen to the current one, after whatever the last glide had not reached. A figure turned round on a reversed path walks back along it.
- **Sort after the moves.** Depth was set in `update`, before SpriteKit ran the frame's moves, so it trailed the drawn position by a frame. It is now set in `didEvaluateActions`.
- Rejected: sorting a gliding figure by the further back of its two ends, as animals do. It hides the figure, but it still walks through the building.

## Risks

- A carrier redirected within one snapshot may have left its last tile off its new path; it then goes straight to the new tile, as before.
