## Why

Buildings look simple and are stretched up close. Roofs are single textured slabs, walls are plain boxes, windows are black rectangles, and every building stands on a hard tan diamond. Art ships at 2x, so an iPhone already stretches it 1.5x at zoom 1, 3x at zoom 2 and 6x at zoom 4.

A study rendered real samples next to today's art ([design canvas](https://claude.ai/artifact/UrdrLchiaJ324hobKzj9yc)). The owner approved option B for every building (rich shared parts, new light, soft ground edges) and, later, option C (plants, props, variants) for houses, the town center and the market.

## What Changes

The rollout has four steps. Old and new art never show together in a released game, because their light and colours differ too much. Steps 1 to 3 land with the new look switched off; step 4 switches it on.

1. New light, soft plot edges and richer shared parts in IsoKit, behind one switch that is off.
2. Each building family checked in the new look and its faults fixed.
3. Dressing and variants for houses, the town center and the market.
4. Switch on and render everything at 2x, including construction stages, moving parts and night lights.

A fifth step, a 4x close-up set, moved to the change `add-close-up-art`.

## Capabilities

### Modified Capabilities

- `iso-art-kit`: a second, richer look and the rules for switching to it.

## Impact

- `Tools/IsoKit` (steps 1 to 4). Recipes keep calling the same parts.
- `Resources/Kit.atlas`: unchanged until step 4.
- `Packages/CityRender2D`: the content gate's grounding rule (step 4).

## Cost

The switch's measured sizes are in design D6. The study's estimates for the close-up set moved with it to `add-close-up-art`.
