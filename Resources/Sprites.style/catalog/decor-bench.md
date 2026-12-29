---
source = "isokit"
---
## Function

A bench to sit on, on grass or on paving. The player turns it.

## Visual identity

Slatted boards on iron legs, with a pot of flowers at one end. It faces one of the two directions the camera sees from the front; the back would hide the seat in the other two. Design canvas: https://claude.ai/artifact/1NdNNSzaDcbfudU23TC1Bm (look B).

Each sprite has a `-winter` twin in `SnowDecor.atlas`, so the list below names each once. The game shows
the twin in place of the sprite while the calendar is in winter.

## Sprites

- `decor-bench-s` — faces +y, screen down-left
- `decor-bench-e` — faces +x, screen down-right

## Recipe

- Recipes: `decor-bench-s`, `decor-bench-e` (IsoKit, `DecorStreet.swift`)
- Cell: 1×1 footprint, 48 pt high
