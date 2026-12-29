---
source = "isokit"
---
## Function

The centre of a square, on grass or on paving. It takes 2×2 tiles.

## Visual identity

A round stone basin with two bowls above it. Water falls in arcs from bowl to bowl and into the basin; four pots of flowers stand at the corners. Design canvas: https://claude.ai/artifact/1NdNNSzaDcbfudU23TC1Bm (look B).

`decor-fountain-winter` in `SnowDecor.atlas` takes the place of all five while the calendar is in winter: the
water is ice, and icicles hang from the bowls.

## Sprites

- `decor-fountain` — without the falling water
- `decor-fountain-operational-0` — running water, frame 0
- `decor-fountain-operational-1` — running water, frame 1
- `decor-fountain-operational-2` — running water, frame 2
- `decor-fountain-operational-3` — running water, frame 3

## Recipe

- Recipe: `decor-fountain` (IsoKit, `DecorStreet.swift`)
- Cell: 2×2 footprint, 128 pt high
- Operational frames: 4
- Moving part: water
