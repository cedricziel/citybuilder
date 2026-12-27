## Context

`replace-generative-sprites-with-isokit` ships a `@2x` linear atlas (its D7) and rejected `@3x`, because it would triple texture memory for a difference seen only at maximum zoom. This change reopens that decision.

## Goals / Non-Goals

**Goals:** buildings that stay sharp when the player zooms in.

**Non-Goals:** replacing the `@2x` atlas; ground, road and shore art; image generation or third-party art.

## Decisions

### D1. A set beside the atlas

The close-up set does not replace the `@2x` atlas: it loads only while the player is zoomed in, and ships only if the measurements allow it.

## Open Questions

- ASTC or PNG.

## Risks / Trade-offs

- **[4x memory]** See the proposal's cost table. Frame time and memory are measured before anything ships.
