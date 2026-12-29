---
source = "isokit"
---
## Function

A street lamp. It stands on grass or on paving, and lights the ground round it at night.

## Visual identity

A slim iron post on a stone foot, with a glazed lantern on top and a basket of coral flowers on an arm. In winter the basket is green and snow lies on the lantern. Design canvas: https://claude.ai/artifact/1NdNNSzaDcbfudU23TC1Bm (look B).

Mediterranean, East Asian and Middle Eastern towns have their own: a limewashed pier with a lantern, a paper lantern on a red post, a brass lantern on a sandstone column.

Each sprite has a `-winter` twin in `SnowDecor.atlas`, so the list below names each once. The game shows
the twin in place of the sprite while the calendar is in winter.

## Sprites

- `decor-lamp`
- `decor-lamp-mediterranean` — Mediterranean: a limewashed pier with a lantern
- `decor-lamp-east-asian` — East Asian: a paper lantern on a red post
- `decor-lamp-middle-eastern` — Middle Eastern: a brass lantern on a sandstone column

## Recipe

- Recipe: `decor-lamp` (IsoKit, `DecorStreet.swift`)
- Cell: 1×1 footprint, 80 pt high
- Its light: `decor-lamp-light`
