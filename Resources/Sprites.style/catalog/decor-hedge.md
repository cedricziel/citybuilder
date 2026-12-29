---
source = "isokit"
---
## Function

A clipped hedge that runs along a street or round a garden.

## Visual identity

Dark green box, one metre high. A clipped ball marks an end, a corner or a crossing; a straight run stays plain. Evergreen, so it only takes snow on top. Design canvas: https://claude.ai/artifact/1NdNNSzaDcbfudU23TC1Bm (look B).

Each sprite has a `-winter` twin in `SnowDecor.atlas`, so the list below names each once. The game shows
the twin in place of the sprite while the calendar is in winter.

## Sprites

- `decor-hedge-c0` — on its own
- `decor-hedge-c1` — joins +x
- `decor-hedge-c2` — joins +y
- `decor-hedge-c3` — joins +x, +y
- `decor-hedge-c4` — joins -x
- `decor-hedge-c5` — joins +x, -x
- `decor-hedge-c6` — joins +y, -x
- `decor-hedge-c7` — joins +x, +y, -x
- `decor-hedge-c8` — joins -y
- `decor-hedge-c9` — joins +x, -y
- `decor-hedge-c10` — joins +y, -y
- `decor-hedge-c11` — joins +x, +y, -y
- `decor-hedge-c12` — joins -x, -y
- `decor-hedge-c13` — joins +x, -x, -y
- `decor-hedge-c14` — joins +y, -x, -y
- `decor-hedge-c15` — joins +x, +y, -x, -y

## Recipe

- Recipe: `decor-hedge` (IsoKit, `DecorRecipes.swift`)
- Cell: 1×1 footprint, 64 pt high
- Joins: the mask counts +x as 1, +y as 2, -x as 4 and -y as 8, like the arms of a road
