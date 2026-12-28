---
source = "svg"
---
## Function

The winter look of the beach and the surf. The renderer swaps it in for
`terrain-beach` and the `beach-water` transitions while the calendar is in winter.

## Visual identity

Painted by `scripts/art/ground.py`. Colder, paler sand under thin old snow, with a ragged line of snow above the wet edge. The line runs on from tile to tile. Lit by the winter light the snow uses; the warm summer sun would keep the sand tan.

## Sprites

- `terrain-beach-winter` — canonical static base
- `terrain-beach-winter-0` — animation frame 0
- `terrain-beach-winter-1` — animation frame 1
- `terrain-beach-water-t0-winter` — patch of sand among water corners
- `terrain-beach-water-t1-winter` — transition, mask 1
- `terrain-beach-water-t2-winter` — transition, mask 2
- `terrain-beach-water-t3-winter` — transition, mask 3
- `terrain-beach-water-t4-winter` — transition, mask 4
- `terrain-beach-water-t5-winter` — transition, mask 5
- `terrain-beach-water-t6-winter` — transition, mask 6
- `terrain-beach-water-t7-winter` — transition, mask 7
- `terrain-beach-water-t8-winter` — transition, mask 8
- `terrain-beach-water-t9-winter` — transition, mask 9
- `terrain-beach-water-t10-winter` — transition, mask 10
- `terrain-beach-water-t11-winter` — transition, mask 11
- `terrain-beach-water-t12-winter` — transition, mask 12
- `terrain-beach-water-t13-winter` — transition, mask 13
- `terrain-beach-water-t14-winter` — transition, mask 14
- `terrain-beach-water-t15-winter` — pool of water among beach corners

Packed in `SnowShore.atlas`, which is loaded and released with the other winter art.

## Recipe

- SVG generator: `scripts/art/terrain_tiles.py` (`full`, `beach_water`)
- Texture: `scripts/art/ground.py` (`winter_beach`)
