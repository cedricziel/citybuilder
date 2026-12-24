## Why

The spec promises a launch check for missing sprites in debug builds, and nothing calls it (#563). A missing sprite shows as a magenta placeholder and goes unnoticed until someone sees it.

## What Changes

- A test in `CityRender2D` compares every catalogued sprite name with the committed PNGs, so missing art fails CI before the merge.
- The launch check that nothing called, `SpriteAtlas.assertCatalogComplete()`, is removed.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `sprite-asset-pipeline`: art is checked in tests, not at launch.

## Impact

`CityRender2D` and its tests. Nothing changes at runtime.
