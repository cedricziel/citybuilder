---
source = "isokit"
---
## Function

Paving for a square or a path. People walk on it; carts need a road.

## Visual identity

Warm limestone slabs, a little darker than a house wall, in rows whose joints run on from tile to tile. Kerb stones edge the open sides only, so a square of any shape gets one border. A road or the town center beside it counts as a neighbour, so no kerb stands towards them. In winter the slabs are swept: cold grey stone, with snow left in the joints and on the kerb. Design canvas: https://claude.ai/artifact/1NdNNSzaDcbfudU23TC1Bm (look B).

Each sprite has a `-winter` twin in `SnowDecor.atlas`, so the list below names each once. The game shows
the twin in place of the sprite while the calendar is in winter.

## Sprites

- `decor-paving-c0` — on its own
- `decor-paving-c1` — joins +x
- `decor-paving-c2` — joins +y
- `decor-paving-c3` — joins +x, +y
- `decor-paving-c4` — joins -x
- `decor-paving-c5` — joins +x, -x
- `decor-paving-c6` — joins +y, -x
- `decor-paving-c7` — joins +x, +y, -x
- `decor-paving-c8` — joins -y
- `decor-paving-c9` — joins +x, -y
- `decor-paving-c10` — joins +y, -y
- `decor-paving-c11` — joins +x, +y, -y
- `decor-paving-c12` — joins -x, -y
- `decor-paving-c13` — joins +x, -x, -y
- `decor-paving-c14` — joins +y, -x, -y
- `decor-paving-c15` — joins +x, +y, -x, -y

## Recipe

- Recipe: `decor-paving` (IsoKit, `DecorRecipes.swift`)
- Cell: 1×1 footprint, 48 pt high, flat on the ground
- Joins: the mask counts +x as 1, +y as 2, -x as 4 and -y as 8, like the arms of a road
