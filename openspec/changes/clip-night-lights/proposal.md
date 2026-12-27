## Why

Lit windows shine through onto the roof of the house in front (#865). Lights are drawn over the night shade, and so over every building too.

## What Changes

- A night light (window, pane, hearth or fire glow) shows only where nothing drawn after its building covers it: a building, a tree or a rock. Pixel by pixel, so gaps show light and soft edges dim it.
- What shows keeps its brightness, colour and size.

## Capabilities

### Modified Capabilities

- `rendering-2_5d`: a new requirement for what covers a night light.

## Impact

CityRender2D only. Generated data written by `make sprite-data`: copies of the lights art, the alpha of every building, tree and rock sprite as grey PNGs, and the lit boxes; about 5 MB in the bundle. No saves, no simulation.
