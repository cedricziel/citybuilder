# Release slice: safe autosave for 24 December 2026

This is the smallest change that makes autosave safe to ship. The rest of `safe-town-saves` follows after the release.

- Canvas: https://claude.ai/artifact/U3mvsdmcmbfF5fFBEKjNxF. Build the row "Tonight: Option A, first step".
- Release targets: iPhone, iPad and Mac. The release workflow does not build Apple TV, but the TV app must still compile.

## Guarantees

1. No game's save replaces another game's save.
2. The existing save survives the update, and a later return to an older build.
3. The player can open every town that has a save.
4. A save from a newer app version is never hidden and never overwritten.

## Two PRs

| PR | Base | Content | Ships alone? |
|---|---|---|---|
| **A** `feat/town-ids` | `main` | Game IDs, legacy save, Your Towns list. No autosave. | Yes. It also fixes a loss `main` has today: the first manual save or Quit to Title of a new game replaces the old town. |
| **B** #442, reworked | A | Autosave with the review fixes | Only on top of A |

Two threads can work at once. B's persistence and Mac commits don't touch A's files, except the three shells. When A is ready, rebase #442 onto A and set its base to A. Do not merge B before A.

## PR A: every game has its own save

### Behaviour

- **A1. IDs.** `GameSession` gets `public internal(set) var gameID = UUID()`. A session that nobody assigned an ID to therefore writes a new file and never an existing one.
- **A2. Opening a save.** `TitleScreenViewModel.commit(world:isNewGame:gameID:)` takes an optional ID, nil by default, and sets it on the session after the factory returns. Only opening a save passes an ID. New Game, starting a chapter, Retry and Next chapter pass none, so each is a new town.
- **A3. Continue** opens the most recently written save, as today. `continueRequested()` and the list share one `open(gameID:)`.
- **A4. Manual save** in all three shells writes to `session.gameID`. Delete `defaultGameID` from the shells. On Apple TV, `didSave` gets `session.gameID` too.
- **A5. Legacy save.** `SaveStore.adoptLegacySave()` renames `00000000-0000-0000-0000-000000000001.json` to `<new UUID>.json`, and its `.json.bak` with it if there is one.
  - It is a rename in the same folder. Never copy, parse, rewrite or delete the file. The file date stays, so Continue still finds it.
  - If the rename fails, leave the file. It still lists, opens and saves under its old ID.
  - Call it once in the iPhone/iPad and Mac app `init`, before the title screen reads saves. Do **not** call it on Apple TV: iCloud holds a record with that ID and would restore it. There the old town keeps its ID, and new games still get their own.
  - Why it matters: an older build opens the newest save, whatever its ID, but always writes to the legacy ID. With the legacy slot empty, that write replaces nothing. The next update adopts it as one more town.
- **A6. Your Towns.** A title button under Continue, shown when there are two or more saves. It opens a sheet, newest first.
  - Row title: "Medieval · 1206", or the chapter title when `world.chapterRules.chapterID` is set. Second line: residents, with the year for a chapter. Third line: "Played 2 hours ago".
  - Scenario games show as ordinary towns for now. The save does not record which scenario it was.
  - The sheet lists files at once by date, then loads the saves one at a time off the main actor to fill in the details. Stop when the sheet closes.
  - A save that fails to load stays in the list with its date and "This town can't be opened". The row is disabled. The file is not touched.
  - Tapping a row opens the town. If that fails, the alert shows on the sheet itself, because the title's alert can't show under a sheet.
  - No delete, rename, sections or stored metadata tonight. The small picture is optional: use `BuildingIconLoader`, or leave it out.
  - The title menu gets a fifth button. Wrap it in `ViewThatFits(in: .vertical)` with a scrolling fallback, so iPhone landscape reaches every button.
- The save file format does not change. `SaveFile.currentVersion` stays 12.

### Files

- `Packages/CityPersistence/Sources/CityPersistence/LegacySlot.swift` (new)
- `Packages/CityUI/Sources/CityUI/CityUI.swift` (`gameID`)
- `Packages/CityUI/Sources/CityUI/TitleScreenViewModel.swift`: `open`, `commit`, and `listSaves()` on `SaveStoreFacade`. Give `listSaves()` a default that returns `mostRecentSave()`, so the test doubles still compile.
- `Packages/CityUI/Sources/CityUI/SavedTownsModel.swift`, `SavedTownsView.swift` (new), `TitleScreenView.swift`
- `Packages/CityUI/Sources/CityUI/Resources/Localizable.xcstrings`, English and German: "Your Towns" / "Deine Städte", "Played %@" / "Gespielt: %@", "This town can't be opened" / "Diese Stadt lässt sich nicht öffnen". Reuse `count.resident`.
- `Apps/CitybuilderiOS/CitybuilderiOSApp.swift`, `Apps/CitybuilderMac/CitybuilderMacApp.swift`, `Apps/CitybuilderTV/CitybuilderTVApp.swift`
- `design/web`: `SavedTowns` component, `showTowns` on `TitleScreen`, `docs/SavedTowns.md`, the export in `src/index.ts`, and `.design-sync/previews/SavedTowns.tsx`

### Acceptance tests

CityPersistence, on a temporary folder with the real `AtomicDiskWriter`:

- `the legacy save moves to its own ID byte for byte and keeps its date`
- `adopting twice, or with no legacy save, changes nothing`
- `a damaged or newer-version legacy save is moved, not dropped`
- `a legacy save that can't be renamed stays loadable`
- `after a downgrade writes the legacy slot again, both towns survive the next update`. Simulate the old build by saving another world to the legacy ID.

CityUI:

- `a new game never saves over an existing town`: save A, start B, save B twice, then load A and compare it with the original.
- `Continue and Your Towns save back to the town they opened`
- `Retry and Next chapter start new towns`
- `Your Towns lists every save, newest first`
- `a save that can't be loaded stays listed and disabled`
- `Your Towns shows only with two or more saves`

## PR B: rework #442 on top of A

Keep #442's commits and add fixes. Numbers in brackets are the review's findings.

- **B1. Follow the session's ID (1).** `AutosaveCoordinator` takes `(UUID, World)` from its provider and reads the ID when it takes the snapshot. The shell factory attaches the hub before `commit` sets the ID, so reading it once at attach would be wrong. `AutosaveHub` no longer takes a `gameID`.
- **B2. One writer (4).** `SaveStore.save`, `autosave`, `load` and `delete` share one lock. Every write carries a ticket from a counter in the store, taken on the main actor with the snapshot. The store drops a write whose ticket is older than the last one written for that game.
  - Use tickets, not ticks: after a backup loads, a valid newer save can have a lower tick.
  - Guard the counter with its own lock, so taking a ticket never waits for the disk.
  - `AtomicDiskWriter` uses a unique temporary name per write.
- **B3. Manual saves go through the hub (4, 6).** `AutosaveHub.save(session)` writes, throws on failure, and records the tick and time in the coordinator. The three shells' `onSaveGame` calls it. With autosave off, it writes straight to the store.
- **B4. Newer versions (2).** `load` rethrows `unknownVersion` and never falls back to the backup for it. `save` and `autosave` throw instead of replacing a file from a newer version.
- **B5. Rhythm (7).** A season change saves only when at least 120 s have passed since the last attempt. The five-minute trigger stays. At most about three minutes of play are lost in a crash at 1×.
- **B6. Older results (6).** `record` ignores a result older than the latest one, both success and failure.
- **B7. Leaving a game.** `session.onEnd` requests a save that finishes before it returns, then stops the coordinator. It covers Quit to Title when its own save failed, and starting another game. B3 keeps an unchanged town from being written twice, which would also use up the backup.
- **B8. Mac window (3, 5).** Replace `WindowGroup` with `Window("Citybuilder", id: "main")`, which has no New Window command.
  - Add an `NSApplicationDelegateAdaptor`. `applicationShouldTerminateAfterLastWindowClosed` returns true, and `applicationWillTerminate` saves. Remove the view's `willTerminate` hook.
  - The hub holds the session strongly until `onEnd`, so closing the window can't free it before the save.
  - Quit Without Saving still stops the coordinator first.
- **B9. Apple TV off.** The TV shell creates its hub with `isEnabled: false`. Autosave there needs the iCloud slice first.
- **B10. A way to test it.** `-uiTestAutosave` (Debug only) keeps autosave on in a test launch and uses a fixed folder in the temporary directory, `citybuilder-ui-test-autosave`, so a relaunch finds the saves. The normal test folder changes with every process.
- **B11. `design/web` (8).** `PauseMenu` gets an `autosaved` caption. Update its preview and the PR's `## Design system` section.
- Update `openspec/changes/add-autosave` to match: "the game's one save slot" becomes "the game's own save", plus the rules in B2, B4, B5 and B8.

### Files

`Autosave.swift`, `SaveStore.swift`, `FileWriter.swift`, `AutosaveTests.swift`, `Apps/Shared/AutosaveHub.swift`, the three shells, `UITestSeed.swift`, `design/web/src/components/PauseMenu/`, `openspec/changes/add-autosave/`.

`AutosaveHub` lives in the app targets, where package tests can't reach it. Keep it to wiring, and put every rule above in `AutosaveCoordinator` or `SaveStore`.

### Acceptance tests

- `save A, start B, autosave B twice: A still loads unchanged`, on real files
- `the coordinator saves to the ID the session has at snapshot time`
- `an older snapshot never replaces a newer save of the same game`: hold an autosave at tick 5 in a blocking writer, request a manual save at tick 25, release, and expect tick 25 on disk
- `parallel saves of one game never fail or leave a damaged file`: 100 writes from two tasks with the real writer
- `a newer-version save throws unknownVersion even with a good backup, and its bytes stay the same after save and autosave`
- `a season change within two minutes of the last save is skipped`
- `an older result never moves the autosave time back or reports a failure`
- `ending a game writes its last state`
- `a manual save counts as the last save, so the next trigger on the same tick writes nothing`
- All existing `AutosaveTests` pass. Move the clock forward in the season tests.

## Checks in the running app

Unit tests don't cover these. Run them on a build of A and B together. On the simulator use a fresh device. On the Mac always pass `-uiTestAutosave`, so no real save is touched.

1. **iPhone and iPad, update path:** install the last release, save a town, install the new build over it. Continue opens the town.
2. **iPhone, the original bug:** play town A, press Home. Start B, press Home, reopen, press Home again. Your Towns lists both, and A opens where it was left.
3. **iPhone, downgrade:** from step 2, install the last release over it, Continue, save, then install the new build again. Every town is still in the list.
4. **iPhone landscape and SE:** every title button can be reached.
5. **Mac:** play, close the window with the red button. The app quits, and the relaunch continues at the last moment. Repeat with Cmd-Q. File has no New Window.
6. **Mac:** Quit Without Saving writes nothing after the click.
7. **Campaign:** start a chapter, quit to title, start it again. Both attempts are listed.

## Go or no-go

- **By 04:30:** A and B are reviewed by someone who did not write them, CI is green, and checks 1 to 7 passed.
- **All true:** merge A, then B.
- **B is late or any B check fails:** ship A without autosave. #442 stays open.
- **A is late or check 1, 2 or 3 fails:** ship neither. `main` then behaves as the last release does.
- Don't fix a failed check in B after 04:30 and merge it untested.

## Known gaps in this slice

- The player isn't told when a backup was loaded in place of a damaged save. It is logged.
- One backup per town, about two minutes old. It protects against a damaged file, not against a bad decision.
- Towns can't be deleted or renamed, so the list only grows.
- Every short try at a new game becomes a town once it is saved.
- The list decodes every save, so it fills in slowly with many large towns.
