# Phone HUD: brief for the design canvas (2026-12-24)

This brief is the input for a Claude Design canvas on the phone HUD. The canvas isn't drawn yet. Under `CLAUDE.md` it needs a "before", two or three options, a recommendation and approval before anyone writes code.

The evidence comes from the [mobile feel audit](2026-12-24-mobile-feel.md), played in the simulator on iPhone 17 (402×874 pt) and an SE-size iPhone (375×667 pt). Screenshots are in `2026-12-24-mobile-feel/`.

## The problem in one paragraph

A phone player plans a town through a small window, and the HUD takes the useful half of it at the moments that matter. Choosing a building covers the site. Positioning it hides its price. The controls used most often, pause, speed and stocks, sit at the top, far from the thumb. Panels open on top of each other because nothing decides which one has the space.

## How much map the HUD covers

I measured the panels in the screenshots and added up their areas, as a share of the whole screen. The figures are good to about two points. "Resting" means the status pill, More button or menu buttons, date chip, First steps chip where it shows, and build bar.

| State | iPhone portrait | iPhone landscape | SE portrait |
|---|---|---|---|
| Resting | 14% | 12% | 19% |
| Build drawer open | 47% | 42% | 66% |
| Stocks tray open | 33% | 31% | 47% |
| Town centre, Details open | 50% | not measured | not measured |
| First steps card open | not measured | not measured | 67% |
| Orders or pause sheet | 54% sheet, map dimmed | 100% for pause | not measured |

The iPhone landscape figures have no First steps chip, because that launch hides it.

## Problems, with evidence

### Planning and placing

1. **The drawer hides the building site.** On iPhone it covers y 412 to 748, on the SE y 238 to 577. It closes after one choice, so a different building costs four taps: category, tile, map, ✓. Repeating the same building costs two. ([25](2026-12-24-mobile-feel/25-se-drawer.png), [17](2026-12-24-mobile-feel/17-land-drawer.png))
2. **The drawer looks finished when it isn't.** On first opening, the last row's prices are cut off, and nothing says there is more below. Locked tiles are too pale to read, which is #426.
3. **Price and materials disappear while you position.** The strip with "House · $50" and "5/4" planks shows only before the ghost exists. ([02](2026-12-24-mobile-feel/02-house-armed-price-strip.png), [04](2026-12-24-mobile-feel/04-clean-tap-ghost.png)) Its hint is also cut off: "Tap to position, then tap ✓ to pla…".
4. **✗ and ✓ move with the building.** They land in a different place each time, over the build bar when the site is low ([08](2026-12-24-mobile-feel/08-ghost-low-confirm-over-bar.png), [26](2026-12-24-mobile-feel/26-se-ghost.png)), over the minimap in landscape ([19](2026-12-24-mobile-feel/19-land-ghost-over-minimap.png)), and over the stocks tray ([18](2026-12-24-mobile-feel/18-land-stocks-under-arrows.png)). In the low case, ✗ sat on top of the Demolish button.
5. **Six round buttons surround a two-tile house.** Four arrows, ✗ and ✓ hide the neighbours you're trying to line up with.

### Reach

6. **Everyday controls are at the top.** In portrait, pause, speed, stocks and More sit at y 70 to 120 of 874. A one-handed player has to shift grip for each. In landscape the build rail is on the left and everything else is at the top.
7. **Several targets are under 44 pt.** From code: pause and speed 38 pt, More about 38 pt, strip ✕ 36 pt, drawer ✕ 32 pt, First steps chip 32 pt high. In the callout, Details, Actions and Demolish are caption-size text 8 pt apart. In the town market, "Buy 1 Buy 5 Sell 1 Sell 5" are lines of text about 14 pt high. ([13](2026-12-24-mobile-feel/13-town-centre-details.png))

### Panels

8. **Nothing decides which panel wins.** Stocks covers an open building callout ([12](2026-12-24-mobile-feel/12-stocks-minimap-inspector.png)), a banner covers stocks, and More covers the pill and speed ([11](2026-12-24-mobile-feel/11-more-menu.png)).
9. **Stocks lists 21 goods, all at zero.** A player opens it to ask "can I afford this?" and gets a table of things they can't make yet. With the minimap on it becomes one column 563 pt tall.
10. **Pause takes the map away.** In portrait the sheet covers the lower half. In landscape it is a white full-screen page. ([20](2026-12-24-mobile-feel/20-land-pause-full-screen.png)) Closing it resumes the game, so you can't look at the town while paused. #412 asks to build while paused.
11. **The first hint covers the thing it teaches.** "Long-press a tile to build" lies over the build bar, the easier way to build. ([01](2026-12-24-mobile-feel/01-first-screen-coachmark.png))
12. **An empty Orders list takes 54% of the screen** for two lines of text. ([15](2026-12-24-mobile-feel/15-orders-sheet-empty.png))

One thing already works well: the **route planner**. It docks at the bottom, leaves the map free, has Undo, Cancel and Commit in fixed places, and says why it can't commit ("A route needs at least two ports."). ([21](2026-12-24-mobile-feel/21-route-planner.png)) Building placement should feel like that.

## Goals

- **See the site while choosing and placing.** While a ghost is on the map, the HUD covers at most 20% of the screen on iPhone and 25% on the SE.
- **Placement controls stay put.** ✓, ✗, price, materials and the reason for a refusal are in one fixed place within thumb reach.
- **Building a row is quick.** Another of the same kind takes at most two taps, and changing kind at most three.
- **One panel at a time.** Opening a panel closes or replaces the one in that space. No panel covers another, or the build controls.
- **Common actions are within thumb reach** in portrait: build, pause, speed, stocks.
- **Paused still shows the town,** with room for building while paused (#412).

## Constraints

- Every target is at least 44×44 pt, with 8 pt between neighbours.
- Draw all options at 402×874, 874×402 and 375×667. Check 667×375 for fit.
- Respect the Dynamic Island, the home indicator and the landscape safe areas. No control within 4 pt of a screen edge, where system gestures start.
- Use realistic long content: "$999,085", German labels, First steps showing, one banner on screen, 21 goods. A new game shows "First steps", so an option without it isn't a real case.
- Keep the parchment panels and the glass bar materials. This is a layout change, not a new look.
- iPhone only. iPad, Mac and Apple TV keep their layouts, but shared components must still work there.
- VoiceOver needs a way to move, place and cancel a building without dragging. If the arrows go, keep an equivalent.
- State what moves and how long it takes. With Reduce Motion on, panels fade.
- The code PR updates `design/web` (dock, drawer, tool strip, placement controls, stocks tray, pause) in the same change.

Fixes A, B, C and F from the audit don't wait for this canvas. Draw the "before" from a build that has them: the ghost then follows taps, controls stay on screen, and stocks no longer push the HUD sideways.

## What the canvas should show

Show these six moments for each option, in portrait, plus moments 1, 3 and 5 in landscape and on the SE:

1. Resting, in a new game with First steps.
2. Choosing a building.
3. Positioning a building low on the map, with an unaffordable or blocked site.
4. Stocks open.
5. Paused, with the town visible.
6. A building's callout with its actions, and the town market.

Directions worth exploring:

- **Option 1, placement bar.** Keep the top pill. While a ghost is up, one bar replaces the build bar: building, price, materials, ✗, ✓. The ghost follows a tap or a drag, and the four arrows go away or move into the bar.
- **Option 2, everything at the bottom.** As option 1, and pause, speed and stocks move into the bottom bar too. The top keeps only read-only numbers.
- **Option 3, a one-row build tray.** The drawer becomes a single scrolling row above the bar that stays open while you build, so changing kind is one tap plus the map and ✓.

I'd start with option 1 plus the one-row tray from option 3. It fixes the two worst moments, choosing and positioning, and leaves the top bar where players know it. Option 2 has better reach but crowds the SE's bottom edge, so the canvas should show whether it fits.

## Questions for the owner

- One-handed portrait, or two-handed landscape: which matters more when they conflict?
- May the map glide after a flick? Today it stops dead. New motion needs approval, so put it on this canvas.
- Should stocks show only goods the town has or needs, with the rest behind "All goods"?
