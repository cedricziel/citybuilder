---
name: verify
description: Build, launch, and drive Citybuilder in the iOS or tvOS Simulator to observe a change at runtime.
---

# Verify Citybuilder at runtime

## Build

```bash
xcodegen generate
xcodebuild -project Citybuilder.xcodeproj -scheme CitybuilderiOS \
  -destination 'platform=iOS Simulator,id=<UDID>' -derivedDataPath <scratch>/dd-ios build
xcodebuild -project Citybuilder.xcodeproj -scheme CitybuilderMac \
  -destination 'platform=macOS' -derivedDataPath <scratch>/dd-mac CODE_SIGNING_ALLOWED=NO build
```

- The Makefile's `DESTINATION_IOS` names `iPhone 16`, which may not be installed. Pick a UDID from `xcrun simctl list devices available`.
- The app lands at `<scratch>/dd-ios/Build/Products/Debug-iphonesimulator/Citybuilder.app`. The bundle id is `com.cedricziel.citybuilder`.

## Launch

1. `xcrun simctl boot <UDID>`, then attach the simulator panel.
2. The first `launch` after a cold boot can time out. If it does, run `xcrun simctl launch --terminate-running-process <UDID> com.cedricziel.citybuilder`.
3. The app has no logging of its own. `log show --predicate 'process == "Citybuilder"'` only shows UIKit noise.

## Flows worth driving

- **Title:** New Game… → One island / Default seed → Start.
- **Town for art shots:** launch with `-uiTestSeedTown` (Debug only); New Game then starts on the seed-0 island with four finished houses beside the town center. Add `-uiTestStartGame` to skip the title (see "In-game shots without input"). The `iso-sprite-authoring` skill covers before/after shots.
- **Build:** Arm a palette button, then tap a grass tile.
  - Starting stock is wood 6 / planks 5 / food 2.
  - Lumberjack (2 wood, $80) succeeds; a house (4 planks) fits too.
  - Locked buildings show a lock and are rejected with "Needs <Tech> research".
- **Camera:** Pinch with two fingers (`touch2_path`) to zoom out and read the whole island. On iOS the point where the pinch starts stays put, and a pinch with Inspect armed does not pan.
- **Touch (iOS):** A tap that moves under 10 pt still places, inspects and demolishes. With road armed, rest 0.6 s and then swipe: the whole road, no tile menu. A swipe under Inspect pans without a jump. Long-press opens the menu under Inspect only.
- **Top bar (iPad):** Check an 11-inch in portrait and landscape in German: the orders entry stays one line, the gear stays on screen, and a tight bar shows the date as its symbol. In landscape with `-uiTestSeason autumn` the date reads "Herbst 1200" whole. On an iPad mini in portrait, `-uiTestSeedPort` fills the bar: a person stands over the population figure and the figure keeps its size.
- **Placement bar (iPhone only):** Arm a building and tap a tile: a bar with cancel and check replaces the build controls; iPad, Mac and Apple TV keep the floating buttons. Check a refused site (reason on top of the bar), a tap on the bottom edge (the map pans above the bar) and a double tap on the check (the second one does nothing). `-uiTestPlace` starts a launch with a ghost already pending.
- **Build tray (iPhone only):** A category button opens one tray over the dock (beside the rail in landscape) and scrolls to it. Scroll, rotate, and arm then cancel: the tray comes back at the same place with the same category highlighted. A second tap on the highlighted category closes it and drops the tool; Road, Demolish and a tile selection close it too.
- **Debt states:** Save a game, quit to title, set `world.economy.balance` below zero in the save JSON (`Library/Application Support/Citybuilder/saves` in `simctl get_app_container <UDID> com.cedricziel.citybuilder data`), then Continue: the deficit hint shows on load, and bankruptcy follows. Use your own simulator.
- **Pause:** The pause button opens the menu. Tap Save Game ("Saved" appears), then Quit to Title. The title screen should now offer Continue, which restores money, buildings, and camera.
- **Failed saves (simulator):** Install a copy under its own bundle id (as for the Mac below), launch with no `-uiTest…` flag and `chmod 500` `Library/Application Support/Citybuilder/saves` in `simctl get_app_container <UDID> <id> data`. Background the app for the failure banner (it shows for a few seconds after you return), or Quit to Title for the Stay / Quit Anyway alert.
- **Shipyard:** launch with `-uiTestSeedShore -uiTestStartGame -uiTestCamera 24.5,73.5,1` and tap the shipyard under the camera. The card offers "Cancel the order" while the seeded order stands and "Order a ship" without one; a slipway without an order is empty and stands still. Order, wait for the ship (one per order, 20 s of game time once the goods are there), order again, cancel, order again. On a port elsewhere with no free ship, "Show me the shipyard" leads back to the card. Apple TV: `testOrderingAShipWithTheRemote`.
- **Demolish on a roof:** With Demolish armed, a tap on a house's roof over empty ground asks to demolish that house; over a road it removes the road.

## In-game shots without input (Mac app)

Debug builds take launch flags that set up a scene, so a shot needs no clicks and no simulator:

| Flag                     | Effect                                                                                                                                                     |
| ------------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `-uiTestSeedTown`        | The seed-0 island with four finished houses by the town center. Add `-uiTestShowcase <category>` (`gather`, `craft`, `town`) and `-uiTestSeason <season>`. |
| `-uiTestSeedDecor`       | The town with the decorated square of the design canvas: a street through paving, a fountain, a statue, lamps, benches, hedges, flower beds and an avenue. Add `-uiTestSeason <season>`. |
| `-uiTestSeedDecor500`    | The town with 500 decorations round it, zoomed out, for frame times.                                                                                        |
| `-uiTestSeedShore`       | A port, a shipyard and a ship on the coast, camera on the port.                                                                                            |
| `-uiTestSeedPort`        | A Renaissance game with a player port, camera on it.                                                                                                       |
| `-uiTestSeedLived`       | The town with farms and workshops working and residents in the houses.                                                                                     |
| `-uiTestSeedFire`        | The town with a fire watch and a granary, two houses burning and two in ruins; a third house catches fire eight seconds in.                                |
| `-uiTestSeedBlight`      | The lived town with seasonal events on, a tick before the blight warning: the marked area appears as the game starts.                                      |
| `-uiTestSeedFever`       | The lived town with seasonal events on, a tick before the fever warning: the marked district appears as the game starts.                                   |
| `-uiTestSeedFestival`    | The lived town with a marketplace and seasonal events on, a tick before the town asks for a festival (two orders).                                         |
| `-uiTestSeedOrders`      | An archipelago game with two accepted orders and two offers. The offers lapse one season in (60 s at 1×), each with its own banner.                        |
| `-uiTestSeedShips`       | An island game with twelve ships in every state, the longest German island names and a wish, for "Ships & islands".                                       |
| `-uiTestSeedArchipelago` | A new archipelago game, the largest map (seed 0), for performance shots.                                                                                   |
| `-uiTestIslandGame`      | An island game on seed 0: hops (or the culture's crop) grow on the colony, not at home. A new game otherwise.                                              |
| `-uiTestSeedWish`        | The same island game with a house at home that lacks only the luxury: the family asks as the game starts. With `-uiTestCulture`.                          |
| `-uiTestOpenStocks`      | Opens the stocks tray under the status pill, for shots of the goods icons.                                                                                 |
| `-uiTestOpenShips`       | With `-uiTestStartGame`, opens "Ships & islands".                                                                                                         |
| `-uiTestWeather <snow\|rain\|fog>` | Forces that weather at once, in any season, again and again (40 s each). Put it before the flags without a value. |
| `-uiTestShowStats`       | Shows the frame rate and the node and draw counts in the corner of the map.                                                                                |
| `-uiTestFirstSteps`      | Keeps the first-hour guide ("First steps" card), which every other `-uiTest…` launch starts with dismissed.                                                |
| `-uiTestStartGame`       | Skips the title and starts the game at once, from the seed above (or a regular new game).                                                                  |
| `-uiTestAutosave`        | Keeps autosave on, which every other `-uiTest…` launch turns off, in a fixed save folder (`citybuilder-ui-test-autosave`) that a relaunch finds. |
| `-uiTestCamera x,y,zoom` | Puts the seeded game's camera on tile (x, y) at that zoom (0.25 to 4).                                                                                     |

1. Build `CitybuilderMac` into your own derived-data folder (above). Then run a copy under a bundle identifier of its own. `cfprefsd` ignores `HOME` and `CFFIXED_USER_HOME`, so the build as it is writes window frames and settings into the owner's `com.cedricziel.citybuilder` preferences:

   ```bash
   mkdir -p <scratch>/iso && rm -rf <scratch>/iso/Citybuilder.app
   cp -R <scratch>/dd-mac/Build/Products/Debug/Citybuilder.app <scratch>/iso/
   plutil -replace CFBundleIdentifier -string com.cedricziel.citybuilder.agentrun <scratch>/iso/Citybuilder.app/Contents/Info.plist
   codesign --force --deep --sign - <scratch>/iso/Citybuilder.app
   ```

   When you are done, `defaults delete com.cedricziel.citybuilder.agentrun`.
2. Launch your binary, never the bundle id, so you never touch an instance someone else is running:

   ```bash
   .claude/skills/verify/launch-mac-behind.sh <scratch>/iso/Citybuilder.app \
     -uiTestSeedTown -uiTestStartGame [-uiTestSeason autumn] [-uiTestCamera 40.5,61.5,0.5]
   ```

   - Put value flags first and the `-uiTest…` flags last. After a flag without a value, AppKit reads a later bare `NO` as a file to open, and no window appears.
   - The script launches in the background, windowed, and prints the process ID. If the app comes to the front in the first 10 seconds, the script quits it and fails: find out why before you launch again, because the owner may be using the Mac.
   - Windowed needs `-Citybuilder.macLaunchFullscreen '<false/>'`, which the script passes. `NO` arrives as a string, the game ignores it, and the app covers the owner's screen.

   A background launch sometimes opens no window. `open -g <app>` again sends a reopen event, and SwiftUI opens one.

3. Find your window by your process: `pgrep -f '<scratch>/iso/.*/Citybuilder'`, then the window whose owner PID matches in `CGWindowListCopyWindowInfo`.
4. `screencapture -x -o -l<windowid> shot.png` captures only that window, even behind others.
5. Quit your instance (`kill <pid>`).

**A title screen with saves** (Continue, Your Towns): that folder is named after the process ID, so fill it from a wrapper script that then `exec`s the binary, which keeps the ID. A game with no active window sometimes needs `open -g <app>` once more.

```sh
export TMPDIR="$(getconf DARWIN_USER_TEMP_DIR)" CFFIXED_USER_HOME=<scratch>/fakehome
mkdir -p "${TMPDIR%/}/citybuilder-ui-test-$$" && cp <scratch>/seed/*.json "${TMPDIR%/}/citybuilder-ui-test-$$/"
exec <scratch>/iso/Citybuilder.app/Contents/MacOS/Citybuilder \
  -Citybuilder.macLaunchFullscreen '<false/>' -ApplePersistenceIgnoreState YES -uiTestSeedTown
```

Write the seed files with `SaveStore.save` from a throwaway package test. `CFFIXED_USER_HOME` is a second guard: a build without `DEBUG` ignores the flag, and would otherwise use the player's saves.

Any `-uiTest…` flag also gives the launch a save folder of its own under the temporary directory (and, on Apple TV, an in-memory iCloud), so pause-menu and quit-to-title saves never touch the player's games or Continue slot.

Never click, type or use accessibility actions in a Citybuilder window: another session, or the owner, may be playing a build with the same bundle id.

## Apple TV

The tvOS simulator runtime is a separate download of several GB. Check `xcrun simctl list runtimes | grep tvOS` first, and run `xcodebuild -downloadPlatform tvOS` only with enough free disk. Building for `generic/platform=tvOS Simulator` works without the runtime; launching does not.

1. Pick an Apple TV simulator: `xcrun simctl list devices available | grep 'Apple TV'`.
2. Build:

   ```bash
   xcodebuild -project Citybuilder.xcodeproj -scheme CitybuilderTV \
     -destination 'platform=tvOS Simulator,id=<UDID>' -derivedDataPath <scratch>/dd-tv build
   ```

3. The app lands at `<scratch>/dd-tv/Build/Products/Debug-appletvsimulator/Citybuilder.app`. Install and launch it with `xcrun simctl boot <UDID>`, `xcrun simctl install <UDID> <app>`, then `xcrun simctl launch <UDID> com.cedricziel.citybuilder`.
4. Screenshots: `xcrun simctl io <UDID> screenshot <file>.png`.
5. Remote presses: Xcode 27 ships no Simulator.app, so drive the remote from the `CitybuilderTVUITests` UI-test target (`Apps/CitybuilderTVUITests/TVWalkthroughTests.swift`). It presses `XCUIRemote` buttons, asserts focus, and saves a screenshot per step:

   ```bash
   TEST_RUNNER_WALKTHROUGH_DIR=<scratch>/walk xcodebuild test -project Citybuilder.xcodeproj \
     -scheme CitybuilderTV -destination 'platform=tvOS Simulator,id=<UDID>' \
     -derivedDataPath <scratch>/dd-tv [-only-testing:CitybuilderTVUITests/TVWalkthroughTests/<test>]
   ```

   - Add a test for each new flow. Its `focus(_:)` helper presses toward an element until it holds focus.
   - PR CI only builds the tvOS app (the walkthroughs run nightly on `main`, `tv-walkthrough.yml`), so run the whole walkthrough suite after any change to the HUD's layout: a view that grows can cut the remote's way to its neighbours (#627).
   - Each test launches with `-uiTestResetSaves`, which the Debug app honours by deleting its save folder and swapping in an empty pending-upload list and a signed-out, in-memory iCloud, so saves from manual runs (step 6) or from iCloud do not move the title's focus to Continue.
   - The test creates the screenshot folder and fails when it cannot write a screenshot.
   - `-uiTestSeedPort` (Debug only) starts a Renaissance game with a player port under the camera, for the Routes and manifest-editor walks.
   - `-uiTestKeptTwice` (Debug only) changes a town both on the device and in the in-memory iCloud before the launch sync, so the title shows the "Both towns are kept" banner.
   - `-uiTestKeptInPlay` (Debug only) changes a synced town in the in-memory iCloud after the launch sync: Continue, then Save Game in the pause menu, shows the banner during play.
   - The test class is `@MainActor` and has no `setUp`, because Swift 6 isolation rejects an override there.
   - With an older Xcode that still has Simulator.app, choose I/O > Show Apple TV Remote, or use the keyboard with the simulator window focused (arrow keys move, Return selects, Escape is Back, Space is Play/Pause).

6. Saves live in Caches on Apple TV: `xcrun simctl get_app_container <UDID> com.cedricziel.citybuilder data` then `Library/Caches/Citybuilder/saves/`.

## Gotchas

- **One simulator per session.** Parallel sessions on this repo install builds with the same bundle id. If two share a simulator, each overwrites the other's app and data container: saves appear or vanish, and Continue fails with errors from code you didn't write. Pick a simulator no other session is using, and when the app misbehaves, check `log show --predicate 'process == "Citybuilder"'` for messages your branch doesn't contain.
- **Continue row loads asynchronously.** Right after launch, New Game sits where Continue will appear. Wait about 3 s before tapping.
- **Finding a tile's screen position.** The building card shows no position. Launch with `-uiTestCamera x,y,zoom`, which puts that tile in the middle of the map, and count from there: at zoom 1 an x-step is about (+32, +16) pt and a y-step about (−32, +16) pt.

- **Stale art after sprite changes.** Incremental `xcodebuild` doesn't recompile an `*.atlas` folder when PNGs inside it change, because the folder's own timestamp stays the same. Run `touch Resources/*.atlas` before building, then check that the timestamp of `Citybuilder.app/Kit.atlasc/Kit.1.png` is new.

- Sheet transitions are slow. Take a second screenshot before deciding a tap failed.
- To check art, render the files in `Resources/*.atlas/*.png` onto a magenta contact sheet with PIL. Wrong-image bugs are obvious there and hard to see in-game.
- **Tap coordinates on the iPhone 17 Pro Max.** Screenshots come back 921×2000 (from 1320×2868); device points are screenshot pixels × 0.478. The Continue button is near (220, 475), New Game near (220, 553), the dialog's Start near (384, 615–670) depending on how many sections the dialog has.
- **Build only what's committed.** When the working tree holds unfinished work, build HEAD from a throwaway worktree: `git worktree add --detach <scratch>/verify-head HEAD`, then `xcodegen generate` and `xcodebuild` there with its own `-derivedDataPath`.
- **Seasons take time.** A season lasts one minute of game time, so winter starts three minutes into a new game. Use the wait for other work instead of polling.
