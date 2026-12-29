## Why

A town has nothing pretty to buy. A player who builds for beauty had over $13,000 left after the temple and "nothing new asked to be built" (#791): no tree to plant, no garden, no square. In #765 a small town had about $23,000 after an hour. Between the houses there is only grass.

## What Changes

- **Eight pieces:** paving $10, hedge $15, flower bed $20, bench $20, tree $25, lamp $30, fountain $400, statue $600. All are there from the start, without research. They cost money only.
- **A Decor section** next to Town, Gather and Craft.
- **An avenue with one finger.** Drag along a road, and trees stand on both sides. One Undo takes the row back.
- **All the money comes back** when a piece is removed. Buildings still give half.
- **The town answers.** People stroll on the square, sit on benches and gather at the fountain. A house card says that its family loves the street. No number changes.
- **Paving is for people.** Carts and deliveries still need a road.
- **Seasons, night and cultures:** snow and berries in winter, light at night, and four looks for tree, lamp, statue and fountain.

Not in this change: upkeep, a bonus for houses, a goal that asks for decorations, walls, finer lamps and paving by age, moving buildings.

## Capabilities

### New Capabilities
- `decorations`: the pieces and their prices, where they may stand, paving, removing, undo, and what fire and rivals do with them.

### Modified Capabilities
- `forestry`: lumberjacks and foresters leave decorated tiles alone.
- `persistence-save-load`: old saves have no decorations, and the save version stays.
- `platform-shells`: the Decor section, placing rows, removing, the undo pill, the line on the house card.
- `rendering-2_5d`: pieces that join, winter, night, draw order, roads beside paving, and the people.

## Impact

- **CityCore:** a layer of its own beside the buildings, two commands, the pieces in the game data and its generator, one question "is this tile taken?" for every place that asks today.
- **CityRender2D:** one more pass over the layer, two atlases (summer, and winter only in winter), light for the lamps, people on paving.
- **CityUI:** the section on every device, the row tool, the removal question, about 25 texts in English and German (`design.md` D13).
- **Art:** 56 summer and 56 winter sprites for the first culture, then 24 for the other three, from IsoKit. The study recipes are the start.
- **design/web:** `ThumbBar`, `BuildTray`, `BuildRail`, `BuildDrawer`, `UndoPill`, the demolish question and the sprites.
- **Saves:** no version bump. A town without decorations is saved to the byte as before.
- **Balance:** none. A town without decorations plays exactly as before.
- **Build tools:** no new one.
- **Size:** eight PRs of about 150 to 350 lines, plus tests and art.
- **Order:** independent of `settle-a-new-island`. Archive after `phone-thumb-bar` and `add-placement-undo`, whose requirements it builds on. "Build categories, rail and drawers" was too long for the strict check, so two parts of it are requirements of their own now. New in them are only the fourth section and key 4.
- **Canvas:** [Decorations](https://claude.ai/artifact/1NdNNSzaDcbfudU23TC1Bm).
