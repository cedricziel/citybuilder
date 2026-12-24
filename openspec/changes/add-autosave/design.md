## Decisions

**D1. Coordinator in CityPersistence, glue in CityShell.** `AutosaveCoordinator` takes a `SaveStore`, an `AutosaveClock` and a world provider, so tests inject the clock and a faulting `FileWriter`. `CityUI` does not link `CityPersistence`; `GameSession` only exposes hooks (`onPlayStep`, `onSeasonChange`, `lastAutosave`) and `AutosaveHub` connects them. The hub lives in the `CityShell` target of the CityUI package, which all three apps link, so package tests drive the same wiring the apps run; another test reads the shells' sources to check they still go through it.

**D2. Interval counts play, not idle time.** The shell calls `playStepped()` after every step that ran; a paused game does not step. The interval compares the injected clock to the last attempt. A town whose tick count equals the last saved tick is never rewritten.

**D3. Serial queue, one follow-up.** Autosaves run on one serial queue. A trigger while a write runs sets one pending flag; when the write ends, one more write takes a fresh snapshot. Leaving the foreground uses `queue.sync` and returns only when the file is written (the system may suspend the process right after).

**D3a. One writer, tickets for age.** Manual saves run on the main actor, beside the queue, so `SaveStore` holds one lock for `save`, `autosave`, `load`, `delete` and the iCloud restore. Each snapshot takes a ticket from a counter in the store, and a write with an older ticket than the last one for that game is dropped. Ticks cannot order writes: after a backup loads, a valid newer save can have a lower tick. The counter has its own lock, so taking a ticket never waits for the disk. `AtomicDiskWriter` leaves the temporary file to Foundation, which names each one uniquely.

**D3b. Newer versions.** `load` rethrows `unknownVersion` without trying the backup, and `save`, `autosave` and the restore throw instead of replacing a save from a newer version.

**D3c. Rhythm.** A season lasts one minute at 1×, so a season change saves only 120 s or more after the last attempt. A crash loses at most about three minutes of play.

**D4. Backup only from a good file.** Before writing, the current main file is decoded; only if it decodes does it become `<id>.json.bak`. A corrupt main file never replaces a good backup. A failed backup write does not stop the save.

**D5. Load falls back inside `SaveStore.load`.** All three shells and the title screen already call it, so Continue needs no change. The save's own error is thrown when the backup fails too.

**D6. Bankrupt, lost, unplayed.** `AutosavePolicy.allows` is false at tick 0, when bankrupt (`economy.gameOver`), and when `scenarioLoss` is set. UI-test launches disable the hub and use their own save folder; `-uiTestAutosave` keeps it on, with a fixed folder that a relaunch finds again.

**D7. Off on Apple TV.** Autosave needs the iCloud slice of `safe-town-saves` first. Manual saves still upload. The `.bak` file is not a `.json` save: it is not listed, not uploaded.

**D8. Mac window and quit.** A `Window` scene, so there is one game and no New Window. The app delegate saves when that window closes and in `applicationWillTerminate`, and the app quits when its last window closes. With Settings open it keeps running and the hidden game keeps playing, so the hub holds the session and a title screen that comes on screen ends it before reading the saves. The pause menu's Quit Without Saving stops the coordinator first so it is honoured.

**D9. Scene phase.** iOS and iPadOS save on `.background` (not `.inactive`, which fires for a pulled-down shade). The Mac saves on `.background` and on termination. iOS also saves on `willTerminateNotification`, because a swipe in the app switcher may skip `.background`; the hub observes it, and an unchanged tick writes nothing twice. A clock set back makes the last attempt look like the future, which counts as due.

## Not done

Several backups (#409 part 3). The player is not told when a backup was loaded in place of a damaged save.
