## Why

Art ships at 2x, so an iPhone stretches it 1.5x at zoom 1, 3x at zoom 2 and 6x at zoom 4. The richer look (`raise-building-detail`, archived) holds up better, but close up it is still stretched. This was that change's fifth step.

## What Changes

A separate 4x set of building art, loaded only while the camera is zoomed in, and measured on a small iPhone before it ships.

## Capabilities

### Modified Capabilities

- `iso-art-kit`: close-up art as a separate set.

## Impact

- `Tools/IsoKit`: renders 4x idle art.
- `Packages/CityRender2D`: loads it by zoom, off the main thread.

## Cost

From the study made before the richer look shipped. "Estimate" marks a figure that was not measured.

| | 2x only | With the close-up set |
|---|---|---|
| One building picture in memory | 0.29 MB | 1.40 MB at 4x, 0.35 MB as ASTC |
| Close-up set, a town with 40 looks | none | about 32 MB compressed, 130 MB if not (estimate) |
| Install size | 40 MB atlas | plus 45 to 140 MB, by format (estimate) |
| Drawing a dense town, zoom 0.5 (M1 Pro) | 1.2 ms | 2.3 to 2.5 ms |
| Loading 24 pictures from PNG (M1 Pro) | 8 ms | 127 ms |
| Small iPhone frame rate | not measured | no loss expected with 4x only up close (estimate) |

The `@2x` atlas has grown since the study: see design D6 of `raise-building-detail`.
