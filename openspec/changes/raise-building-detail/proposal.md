## Why

Buildings look simple and are stretched up close. Roofs are single textured slabs, walls are plain boxes, windows are black rectangles, and every building stands on a hard tan diamond. Art ships at 2x, so an iPhone already stretches it 1.5x at zoom 1, 3x at zoom 2 and 6x at zoom 4.

A study rendered real samples next to today's art ([design canvas](https://claude.ai/artifact/UrdrLchiaJ324hobKzj9yc)). The owner approved option B for every building (rich shared parts, new light, soft ground edges) and, later, option C (plants, props, variants) for houses, the town center and the market.

## What Changes

The rollout has five steps. Old and new art never show together in a released game, because their light and colours differ too much. Steps 1 to 3 land with the new look switched off; step 4 switches it on.

1. New light, soft plot edges and richer shared parts in IsoKit, behind one switch that is off.
2. Each building family checked in the new look and its faults fixed.
3. Dressing and variants for houses, the town center and the market.
4. Switch on and render everything at 2x, including construction stages, moving parts and night lights.
5. A separate 4x close-up set, loaded by zoom and measured on a small iPhone.

## Capabilities

### Modified Capabilities

- `iso-art-kit`: a second, richer look and the rules for switching to it.

## Impact

- `Tools/IsoKit` (steps 1 to 4). Recipes keep calling the same parts.
- `Resources/Kit.atlas`: unchanged until step 4.
- `Packages/CityRender2D`: the content gate's grounding rule (step 4) and close-up loading (step 5).

## Cost

From the study. "Estimate" marks a figure that was not measured.

| | Today | With the new look |
|---|---|---|
| Atlas memory, every page loaded | 150 MB at 2x | 150 MB at 2x, plus the close-up set |
| One building picture in memory | 0.29 MB at 2x | 1.40 MB at 4x, 0.35 MB as ASTC |
| Close-up set, a town with 40 looks | none | about 32 MB compressed, 130 MB if not (estimate) |
| Install size | 40 MB atlas | plus 45 to 140 MB, by format (estimate) |
| Drawing a dense town, zoom 1 (M1 Pro) | 0.8 to 1.0 ms | 1.3 ms |
| Drawing a dense town, zoom 0.5 (M1 Pro) | 1.2 ms | 2.3 to 2.5 ms with 4x art; no change with 2x |
| Loading 24 pictures from PNG (M1 Pro) | 8 ms | 127 ms at 4x |
| Small iPhone frame rate | not measured | no loss expected with 4x only up close (estimate) |
