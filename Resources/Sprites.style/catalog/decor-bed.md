---
source = "isokit"
---
## Function

A flower bed that grows with every tile added to it.

## Visual identity

Coral, yellow and white flowers in bands, edged with round field stones on the open sides. In winter the flowers are gone and low evergreens with red berries stand in the snow. Design canvas: https://claude.ai/artifact/1NdNNSzaDcbfudU23TC1Bm (look B).

Each sprite has a `-winter` twin in `SnowDecor.atlas`, so the list below names each once. The game shows
the twin in place of the sprite while the calendar is in winter.

## Sprites

- `decor-bed-c0` — on its own
- `decor-bed-c1` — joins +x
- `decor-bed-c2` — joins +y
- `decor-bed-c3` — joins +x, +y
- `decor-bed-c4` — joins -x
- `decor-bed-c5` — joins +x, -x
- `decor-bed-c6` — joins +y, -x
- `decor-bed-c7` — joins +x, +y, -x
- `decor-bed-c8` — joins -y
- `decor-bed-c9` — joins +x, -y
- `decor-bed-c10` — joins +y, -y
- `decor-bed-c11` — joins +x, +y, -y
- `decor-bed-c12` — joins -x, -y
- `decor-bed-c13` — joins +x, -x, -y
- `decor-bed-c14` — joins +y, -x, -y
- `decor-bed-c15` — joins +x, +y, -x, -y

## Recipe

- Recipe: `decor-bed` (IsoKit, `DecorRecipes.swift`)
- Cell: 1×1 footprint, 64 pt high
- Joins: the mask counts +x as 1, +y as 2, -x as 4 and -y as 8, like the arms of a road
