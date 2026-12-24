---
category: HUD
---

# BuildTray

The iPhone's build tray (`BuildTrayView` in CityUI). One tray holds every visible building, Town, then Gather, then Craft, with a separator between categories. It takes the place of the iPhone's three category drawers; iPad, Mac and Apple TV keep `BuildDrawer`.

- `orientation="row"` sits over the thumb bar in portrait and scrolls sideways. `"column"` sits beside the rail in landscape, under the top bar.
- Tiles are 80 tall and `trayTileWidth(screenWidth)` wide: 72 to 84, so at least 24pt of a fifth tile shows in portrait and the player sees that the row scrolls.
- Picking a tile arms it and leaves the tray open. The `PlacementBar` covers the tray while a building waits.
- The thumb bar highlights the category of the leading tile: `trayCategory(tiles, leading)`.
- `missing` puts the good's icon on a dark red badge, `unaffordable` turns the price red. Both tiles can still be picked.
- `needs` locks a tile: grey sprite, a lock and the tech's name.

```tsx
<BuildTray tiles={newTownTrayTiles} armed="House" />
```
