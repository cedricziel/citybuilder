## Why

Lit windows shine through onto the roof of the house in front (#865). Lights are drawn over the night shade, and so over every building too.

## What Changes

- A night light (window, pane, hearth or fire glow) shows only where nothing drawn after its building covers it: a building, a tree or a rock.
- What shows keeps its brightness, colour and size.

## Capabilities

### Modified Capabilities

- `rendering-2_5d`: a new requirement for what covers a night light.

## Impact

CityRender2D only. Two generated data files (building, tree and rock outlines; lit boxes of the lights art), written by `make sprite-data`. No saves, no simulation.
