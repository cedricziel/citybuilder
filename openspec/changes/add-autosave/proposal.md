## Why

Saving is manual. Only Apple TV reacts to the app leaving the foreground, so on iPhone, iPad and Mac a quit or a kill loses everything since the last visit to the pause menu. The existing Autosave requirement in `persistence-save-load` was never built. Part of #409 (epic #396). It builds on per-town save IDs and the Your Towns list (`feat/town-ids`).

## What Changes

- Autosave into the game's own save, so Continue picks it up, on three triggers: the app leaves the foreground or is about to terminate, a season change at least 120 s after the last save, and five minutes of wall-clock play. Leaving a game saves it too.
- Triggers live in the app shell and a coordinator in `CityPersistence`. The simulation never reads the clock.
- One writer for save files: no snapshot replaces a newer one, and a save from a newer app version is never replaced.
- iPhone, iPad and Mac only. The Mac has one window and quits with it.
- No autosave for an unplayed town, a bankrupt town, a lost scenario, or a UI-test seeded launch.
- The snapshot is taken on the main actor; encoding and writing run on a serial queue. Triggers coalesce. Leaving the foreground writes before returning, because the system may suspend the process.
- The previous autosave is kept as one backup file. Continue falls back to it when the main file fails to load.
- Failed autosave: the existing session banner. Success: a line in the pause menu ("Autosaved 2 minutes ago"), English and German.
- The disk writer replaces the target in one atomic step, so a crash between remove and move can no longer lose the save.

## Capabilities

### Modified Capabilities
- `persistence-save-load`: Autosave rules, backup file, load fallback, atomic replace.
- `platform-shells`: Triggers per platform, feedback, Mac quit without saving.

## Impact

`Packages/CityPersistence` (new `Autosave.swift`, `SaveStore`, `FileWriter`), `Packages/CityUI` (session hooks, banner, pause line), the new `CityShell` target (`AutosaveHub`), the three app shells, `project.yml`, String Catalogs.
