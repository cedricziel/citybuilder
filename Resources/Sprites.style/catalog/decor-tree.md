---
source = "isokit"
---
## Function

A tree for a street, a square or a garden. It is not forest: nobody fells it.

## Visual identity

A young linden with a round crown, small enough to leave the houses behind it in view, in a ring of stones with white flowers at its foot. Bare in winter, with snow on its limbs. Three shapes, so that a row does not repeat. Design canvas: https://claude.ai/artifact/1NdNNSzaDcbfudU23TC1Bm (look B).

Each sprite has a `-winter` twin in `SnowDecor.atlas`, so the list below names each once. The game shows
the twin in place of the sprite while the calendar is in winter.

## Sprites

- `decor-tree` — the smallest
- `decor-tree-v1` — a little taller
- `decor-tree-v2` — the tallest

## Recipe

- Recipe: `decor-tree` (IsoKit, `DecorRecipes.swift`)
- Cell: 1×1 footprint, 112 pt high or as tall as the tree needs
