# Mobile feel: small finger movements and leftover ghosts make building clunky (2026-12-24)

I played to answer one question: why does planning buildings feel clunky on an iPhone? The biggest cause is that the game threw away taps. If the finger moved by even one point, nothing happened and nothing said so. Second, a building waiting for ✓ blocked everything else on the map. The HUD then covers much of the site while you choose, and hides the price while you place.

The HUD layout has its own [brief for a design canvas](2026-12-24-mobile-feel-hud-brief.md).

## Setup

- **Build:** `b1af07a5`, Debug, iOS 27.2 simulator. Later commits on `main` up to `828f7372` were not played. The fixes in #455 and #456 are not in this build.
- **iPhone 17,** 402×874 pt, portrait and landscape. A regular new game with no flags (Sandbox, Single Island, seed 0, Normal), then `-uiTestSeedLived` and `-uiTestSeedShore` with `-uiTestStartGame`.
- **iPhone SE size,** 375×667 pt, mostly portrait, `-uiTestSeedLived -uiTestStartGame -uiTestFirstSteps`.
- **Time:** about 20 real minutes. I created both simulators and deleted them afterwards.
- **Load:** the Mac was busy throughout, with a load average between 55 and 700. I took no timings, and the frame rates in the screenshots don't count.
- **Input:** scripted touches with exact paths. "Measured" below means I saw it happen. "From code" means I read it and didn't play it.

## What each task takes

| Task | Taps | What got in the way |
|---|---|---|
| First house | 4, plus "Got it" | A tap that moves 3 pt is lost. The hint covers the build bar. |
| Another house | 2 | Fine, if both taps are perfectly still |
| A different building | 4 | The drawer closes after each choice and covers the site |
| Move a ghost 5 tiles | 5 arrow taps | Tapping the target tile does nothing |
| Road | 1, plus a swipe | Resting before the swipe opens a menu. Diagonal swipes zigzag. |
| Pan with Road or Demolish armed | not possible (Demolish from code) | You have to put the tool away first |
| Undo a mis-tap | 3 for Demolish, with a confirmation | Refunds half ($25 of $50). There is no undo. |
| Open stocks | 1 | Top of the screen. Lists 21 goods at zero. |
| Pause | 1 | Covers the town. Closing it resumes the game. |
| Plan a route | 4, plus one per stop | Works well |

## Findings: planning and placing

1. **A tap that moves is thrown away.** Measured. A 100 to 120 ms tap that moved 1, 2 or 3 pt did nothing with House armed ([03](2026-12-24-mobile-feel/03-wobble-tap-nothing.png)), with Inspect, and with Demolish. The same tap without movement worked every time ([04](2026-12-24-mobile-feel/04-clean-tap-ghost.png)). Real fingers nearly always move a little.
   _Cause:_ `CityRootView+Gestures.swift:46` starts a pan after 1 pt and cancels the tap. `IsoWorldScene+Pointer.swift:18` and `:74` treat any movement as a drag.
2. **A waiting ghost blocks the map.** Measured. Tapping elsewhere doesn't move it. Picking Road highlights Road, but swipes and taps then do nothing until you find ✗. ([05](2026-12-24-mobile-feel/05-road-armed-ghost-pending.png))
   _Cause:_ `CityUI.swift:365` and `:439` ignore map input while a ghost is pending, and `:293` keeps the ghost when the tool changes.
3. **Hesitating turns a road into a Demolish menu.** Measured. Swiping at once laid 5 tiles. Resting 0.6 s first laid one tile, then opened a "Demolish" popover in the top-left corner. ([06](2026-12-24-mobile-feel/06-hesitant-road-menu.png)) This is #343.
   _Cause:_ the 0.4 s long press runs with any tool, `IsoWorldScene+LongPress.swift:15-24`.
4. **✓ and ✗ land on the build bar, and arrows leave the screen.** Measured on both phones. ([08](2026-12-24-mobile-feel/08-ghost-low-confirm-over-bar.png), [26](2026-12-24-mobile-feel/26-se-ghost.png)) This is #388.
   _Cause:_ `PlacementHUD.swift:103-119` keeps the row inside the safe area but ignores the bar. `TouchPlacementViews.swift:173-179` doesn't limit the arrows.
5. **Pinch zooms around the middle of the screen,** not around your fingers, so the place you're looking at slides away. Measured. ([07](2026-12-24-mobile-feel/07-pinch-zoom-centre.png)) A pinch with Road armed laid no stray road, which I had expected.
   _Cause:_ `GameSession+Pan.swift:43`. The Mac already zooms around the pointer, `MacMapInput.swift:68`.
6. **Demolish ignores a tap on the roof.** Measured. Tapping the house's roof did nothing, and tapping its base worked. With Inspect, the roof works. The difference is confusing because it's the same house and the same tap.
   _Cause:_ `IsoWorldScene+Pointer.swift:31` checks the building's picture only for Inspect. `openspec/changes/tap-selects-building-sprite` specifies the tile rule on purpose, so changing it needs a spec change.
7. **A diagonal road swipe draws a staircase.** Measured: a 130×160 pt swipe laid 12 tiles for $60. ([09](2026-12-24-mobile-feel/09-demolish-and-zigzag-road.png)) This is #411. From code, swiped roads also give no message when tiles are refused, `CityUI.swift:438-449`.
8. **A flick stops dead.** Measured: a 200 pt flick moved the map 190 pt, and it didn't move after that.
   _Cause:_ `CityRootView+Gestures.swift:59-62` has no momentum. New motion needs approval, so this is in the HUD brief.

Panning with a building armed works. So do the clean road swipe, the House callout with "No road: connect it to a road", and the "Demolish House? You get $25 back." question.

## Findings: HUD

The brief has the coverage figures and all layout problems. One finding is a bug and needs no canvas:

9. **Opening stocks pushes the HUD off the screen.** Measured on the SE size with the First steps chip showing. The More button disappeared and Demolish was off the right edge. ([22](2026-12-24-mobile-feel/22-se-resting.png) before, [24](2026-12-24-mobile-feel/24-se-stocks-pushes-hud-off.png) after)
   _Cause:_ `MinimapLayout.swift:48-55` reserves no width for the collapsed First steps chip, so the 344 pt tray plus the chip is wider than the HUD. It also happens on the iPhone 17 in v0.2.13, a regular new game with First steps showing. ([34](2026-12-24-mobile-feel/34-before-stocks-iphone17.png))
10. **Long amounts of money push the More button to the edge.** Measured on the SE size with "$999,085". The status pill keeps its full width, `CityRootView+Build.swift:131-132`.

## Retest: the release candidate

I played the fixes together before release, on a local merge of `main` (`5cc32cf4`) with #441, #455, #458, #460, #462, #463 and #464, on the iPhone 17 and SE sizes. The Mac was busy again (load 11 to 700), so I repeated anything doubtful and took no timings.

| Finding | Now | Screenshot |
|---|---|---|
| 1. Wobbly taps | Fixed. A 3 pt wobble places, inspects and demolishes. | [27](2026-12-24-mobile-feel/27-after-wobble-tap-places.png) |
| 2. A waiting ghost blocks the map | Fixed. A tap moves the ghost, a drag pans, and Road drops the ghost and builds. | [28](2026-12-24-mobile-feel/28-after-tap-moves-ghost.png), [29](2026-12-24-mobile-feel/29-after-switch-to-road.png) |
| 3. Hesitating on a road | Fixed. The road follows the swipe and no menu opens. | [30](2026-12-24-mobile-feel/30-after-hesitant-road.png) |
| 4. Ghost buttons on the build bar | Fixed in the corners, portrait and landscape, on both sizes | [32](2026-12-24-mobile-feel/32-after-corner-buttons.png) |
| 5. Pinch around the middle | Fixed. It zooms at the fingers. | |
| 6. Demolish ignores the roof | Fixed. It asks first. | [31](2026-12-24-mobile-feel/31-after-demolish-roof.png) |
| 9 and 10. Stocks and long amounts push the HUD | Fixed on both sizes | [33](2026-12-24-mobile-feel/33-after-stocks.png), [35](2026-12-24-mobile-feel/35-after-se-stocks.png) |

A save from v0.2.13 opened unchanged, a second town didn't overwrite the first, and every title button can be reached on both sizes. On the SE size in landscape, the drawer, stocks, pause and Details all work.

One medium bug turned up: tapping the same arrow twice in one place moves the ghost to the tile under your finger, because the arrows move away with the ghost. The fix is part of the placement bar (#467).

### Placement bar (#467, at `abc92d3c`)

The bar replaces the build bar while a ghost waits, on both sizes and in both orientations. Low ghosts move above it, a refused spot says why without moving ✓ or ✗, and a quick double tap on ✓ builds one house. The largest material list, three plus money, fits. Two problems were sent back:

- Rotating from portrait to landscape could leave the ghost below the screen edge with ✓ still active.
- In portrait, tapping ✓ again 450 or 700 ms later armed Demolish, whose button appears where ✓ was.

Commit `9d34e226` fixes both, and the arrows. It passed on the iPhone 17 and SE sizes in a second test on another Mac. On an 11-inch iPad I checked it myself: five quick taps on one arrow move the ghost five tiles, ✓ builds one house, and the ghost stays reachable after rotating both ways.

### Autosave (#442, at `a26d3927`)

No town was rolled back, lost or mixed up, on the iPhone 17 or the Mac. I compared the save files as well as the screen.

- **iPhone:** a v0.2.13 town survives the update. Two towns stay apart. Leaving with Home, or swiping the app away from the game or from the home screen, keeps the latest state. A waiting ghost and an open pause menu are still there on return.
- **Mac:** the red button, with and without Settings open, and Cmd-Q save at that moment, and Continue opens the town there. Quit Without Saving leaves the files unchanged. I used an isolated copy of the app and pressed its buttons from a helper inside it.
- **During play:** it saves at season changes, every two to three minutes, and makes no extra towns. A save in the second year caused no hitch (longest gap between frames 33 ms) and showed no banner.

### iPad top bar (#470 and #471, at `b53989bc`)

In v0.2.13 the Orders button is stretched tall and pushes the others aside. With $999,800 in German, the gear, minimap and First steps are cut off on an 11-inch iPad in portrait. ([39](2026-12-24-mobile-feel/39-ipad-bar-before-after.png))

The new bar keeps everything on screen, on the 11-inch iPad in German and English and on the 744 pt iPad mini in German. If the goals and routes buttons show too, the menus can take a second row, and the panels below move down. ([40](2026-12-24-mobile-feel/40-ipad-mini-all-buttons-before-after.png))

At `80286541` the 11-inch bar changed between one and two rows at nightfall and sunrise, because the moon icon is narrower. #471 gives the icon a fixed width, and the bar then stayed at two rows through a full day.

### Season change

The first autumn and the first winter each freeze the game for about 2.5 to 3 seconds in a Release build on the simulator. v0.2.13 does the same, so it isn't new.

| Change | v0.2.13 | Candidate `45b569b2` |
|---|---|---|
| Summer to autumn | 2664 and 2638 ms | 2539 and 2746 ms |
| Autumn to winter | 3036 and 3056 ms | 3008 and 3018 ms |

Spring to summer has no freeze, and neither does the second year (longest gap 34 ms). Only the first appearance of each look is slow.

### Last play before release

I played `b53989bc` for about 12 minutes on the iPhone 17 from a fresh install, then briefly on the 11-inch iPad. There was no crash, no stuck control and no unreadable screen. The town survived Home, a swipe away and Quit to Title. Killing the app without warning goes back to the last autosave.

### Small problems for the next version

11. **Arrows cover the date and First steps** when the ghost is near the top of the screen.
12. **A pinch that starts on a button doesn't zoom.** With one finger on an arrow, ✓, ✗ or a callout, nothing happened, and once it pressed ✗.
13. **One house is told to build a marketplace.** A house on a road that doesn't reach the town centre says "No market in reach: build a marketplace near it", and a banner says "Your town is outgrowing its market". It has no residents, and the real problem is the road. ([37](2026-12-24-mobile-feel/37-market-advice-one-house.png))
14. **Continue has no way out if the newest save can't be read.** It says "You can still start a new game" and doesn't mention Your Towns, where the healthy towns are. ([36](2026-12-24-mobile-feel/36-continue-unreadable-save.png))
15. **Towns look alike in Your Towns.** Three new towns all read "Medieval · 1200, 0 residents" with the same picture. Only the time played tells them apart. ([38](2026-12-24-mobile-feel/38-your-towns-alike.png))
16. **Panning can hide the ghost behind the placement bar** (#467), with ✓ still active.
17. **A town can appear twice after a downgrade.** Going back to v0.2.13, saving, and updating again lists the town at both moments. Nothing is lost.
18. **The first autumn and winter freeze the game** for 2.5 to 3 seconds. See the table above.
19. **"Einw." is squeezed on the iPad mini in portrait.** It reads "EIN…" in a new town and "E:" with $999,800.
20. **"Herbst 12…" is cut off** in the two-row iPad bar, although the row has room.
21. **First steps touches the minimap** by a few points on the iPad mini in landscape. No text is hidden.
22. **Some German text is still English:** "TAX", "UPKEEP" and "NET" in First steps, and the arrows' accessibility labels ("Move nw").
23. **Black bars on the newest iPad mini** (A20 Pro, 756 pt). In the simulator the title screen doesn't fill the display. v0.2.13 does the same. Check it on a real one.
24. **A lumberjack runs out of trees fast.** One placed with "9 trees in reach" was idle in under a minute. The banner explains it, but it hits new players early.
25. **An unanswered crown order disappears** at the end of spring. I saw no message.

## Findings: performance

From code only. Each drawn frame and each touch movement rebuilds a snapshot of the whole world (`CityUI.swift:456-459`, `WorldSnapshot.swift:264`, `IsoWorldScene+Pointer.swift:67`). That could make dragging stutter in a large town. Nobody has measured it, so measure on a phone before anyone optimises it.

## Plan

Ordered by how much better the game feels for the effort. A to F need no canvas. The first three to do are **A, B and F**.

| Item | Status | Canvas | Size | Shares files with |
|---|---|---|---|---|
| A. A small wobble is still a tap | PR #456, closes #343 | No | done | D, E |
| B. The ghost follows taps | PR #455 | No | done | G |
| F. Stocks keep the HUD on screen | new, no issue yet | No | under 100 lines | H |
| C. ✓, ✗ and arrows stay clear of the bar | with #388 | No | 100 to 200 lines | H |
| D. Pinch zooms at the fingers | new, no issue yet | No | about 100 lines | A |
| E. Demolish accepts the roof | new, spec change | No | about 100 lines | A |
| G. Undo, and straight roads | #410, #411 | Undo button and road preview | 2 PRs, 200 to 400 lines each | B, H |
| H. Phone HUD layout | #412, #426 | Yes, one canvas | 3 to 4 PRs | C, F, G |

### A. A small wobble is still a tap

- **Player:** "I tapped and nothing happened."
- **Behaviour:** movement under 10 pt counts as a tap where the finger went down. Long press opens the menu only with Inspect.
- **Accept when:** retest steps 2, 6, 7 and 8 pass, a pan starts without a jump, and Mac and Apple TV are unchanged.

### B. The ghost follows taps

- **Player:** "I picked Road and the map was dead."
- **Behaviour:** a tap moves the ghost, a drag pans, and changing the tool drops the ghost. Only ✓ builds.
- **Accept when:** retest steps 3, 4 and 5 pass, and no tap on the map spends money on a building.

### F. Stocks keep the HUD on screen

- **Player:** "I opened stocks and the menu button vanished."
- **Behaviour:** the tray reserves room for the First steps chip and shows fewer columns. The pill shrinks its text before it pushes More off the edge.
- **Accept when:** retest step 11 passes. Unit tests cover 375, 402 and 440 pt widths with First steps showing, and "$999,085".

### C. ✓, ✗ and arrows stay clear of the bar

- **Player:** "✗ was sitting on Demolish."
- **Behaviour:** keep ✓, ✗ and all four arrows on screen and above the build bar, or beside the rail in landscape. Keep today's look.
- **Accept when:** retest step 9 passes in the four corners, in both orientations, on 375 and 402 pt widths.

### D. Pinch zooms at the fingers

- **Player:** "I zoom in on my town and it slides away."
- **Behaviour:** the tile under the middle of the two fingers stays there, except at the edge of the map. Moving both fingers also pans.
- **Accept when:** in a unit test, the tile under the pinch point moves less than 2 pt over a 0.6 to 1.6 pinch. Start after A merges.

### E. Demolish accepts the roof

- **Player:** "I tapped the house and it wouldn't demolish."
- **Behaviour:** if the tile under the finger is empty, Demolish takes the building whose picture is there. Occupied tiles, roads included, keep today's rule. The confirmation names and highlights the building.
- **Accept when:** a tap on the roof asks "Demolish House?", and a tap on a road tile behind a house still picks the road. Amend `tap-selects-building-sprite` first. Start after A merges.

### G. Undo, and straight roads

- **Player:** "I missed by one tile and it cost me half the price."
- **Behaviour:** undo the last placement at full refund for a short time. A road swipe previews a straight or single-bend line and builds when you lift the finger, showing length and price.
- **Accept when:** undo restores money and materials exactly. The swipe in retest step 10 makes at most one bend. Lifting on a refused path says why.
- **Design:** the undo rule and the path logic can start now. The button and the preview go on the HUD canvas.

### H. Phone HUD layout

- **Player:** "I can't see where I'm building."
- **Behaviour, acceptance and constraints:** see the [HUD brief](2026-12-24-mobile-feel-hud-brief.md). It includes building while paused, prices while positioning, stocks, target sizes, the first hint and map glide.
- **Order after approval:** placement bar, drawer, panels and stocks, pause.

Proposed new issues, none filed: F, D, E, "Pause hides the town on a phone" (or fold it into #412), and "Measure frame time in a large town on a real iPhone".

## Retest script for A, B, C and F

Use an iPhone 17 (402×874 pt), fresh install, portrait. Coordinates are points. Take a screenshot after each step.

1. New Game…, Start (346,759). Got it (312,787). Town (66,799), then House (75,500).
2. **A.** Path (270,540) to (272,541) to (273,541) in 120 ms. Before: nothing. Expect a ghost.
3. **B.** Tap (120,590). Before: nothing. Expect the ghost to move there.
4. **B.** Drag (200,600) up by 120 pt over 400 ms. Expect the map to pan and the ghost to stay on its tile. Drag back.
5. **B.** With the ghost up, tap Road (270,799), then swipe (60,590) to (130,555) in 500 ms. Before: nothing. Expect the ghost to go and a road to appear (5 tiles, $25 in my run).
6. **A, #343.** Path from (170,590), moving to (174,588) by 600 ms, then to (250,550) at 1100 ms. Before: one tile and a "Demolish" popover. Expect a road along the swipe and no popover.
7. **A.** Put Road away with ✕ on the strip. Place a house at (270,540) with ✓. Tap it with a 3 pt wobble, as in step 2. Expect its callout.
8. **A.** Demolish (336,799), then a wobble tap on the house's base. Expect "Demolish House? You get $25 back." Cancel. A tap on the roof does nothing until E is done.
9. **C.** Town, House, then tap low and to the right, about (330,690). Before: ✗ at (308,807) over Demolish, ✓ at (372,807), two arrows off screen. Expect all six buttons on screen and none over the bar. Repeat near each corner and in landscape at (600,385).
10. **G, later.** Road, then swipe (250,600) to (300,575) to (380,440). Today: a 12-tile staircase for $60.
11. **F.** On an SE-size device (375×667), launch `-uiTestSeedLived -uiTestStartGame -uiTestFirstSteps`. Got it (299,614), then Island (155,53). Before: More vanishes and Demolish leaves the screen. Expect More (356,49) and Demolish (328,625) to stay. Repeat on the iPhone 17 in a new game, Island (155,95).

Steps 7 and 9 depend on the camera. Take positions from the screenshot if the map has moved.

## Check on a real phone

- Does 10 pt of allowed wobble feel right, and does a slow pan start late?
- Can you tap what you mean at the starting zoom, where a tile is about 35×18 pt?
- How far does your thumb reach on your own phone, one-handed?
- Does dragging stay smooth in a large town, and does the phone get warm?
- Do the haptics in #443 help, or do they buzz too often?

## Not verified

- Frame rate, touch delay and any timing, because of the load.
- A large town. The biggest I played had about ten buildings.
- iPhone Pro Max, large text sizes, VoiceOver, and the German HUD.
- In the retest: what the sounds sound like, lifting one finger before the other in a pinch, and a campaign save (there are no chapters yet).
- For the placement bar: spoken VoiceOver, and the longest building names ("Temple Garden", "Kräutergarten").
- For autosave: whether a save makes a sound. From code, it doesn't.
- For the iPad bar: the iPad mini through a full day at `b53989bc`, and a played town with goals and a port. I added those two to a save by hand.
- Season freezes on a real device. All timings come from the simulator.
