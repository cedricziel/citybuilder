---
category: HUD
---

# ThumbBar

The iPhone's thumb bar (`ThumbBarView` in CityUI). It takes the place of `BuildRail` on a phone; iPad, Mac and Apple TV keep the rail.

- `placement="dock"` is a 62pt bar with labels along the bottom in portrait. `"rail"` is a 56pt column without labels on the left edge in landscape.
- At rest it shows Build, Road, Demolish and Stocks. With `building`, while the `BuildTray` is open, those four places hold Done, Town, Gather and Craft. Done closes the tray; a category only scrolls it.
- Pause and Speed keep their places in both. The `StatusPill` of a phone has no controls.
- The `PlacementBar` takes the thumb bar's place while a building waits.

```tsx
<ThumbBar building active="Town" />
```
