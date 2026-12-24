# Proposal

## Why

Every game used to write to one save slot, so the first save of a new game replaced the player's old town. Autosave (#409, PR #442) would have made that happen without a tap. Each game needs its own save, and the player needs to see, open, name and delete those towns without losing one by accident.

[`release-slice.md`](release-slice.md) covers the part for the 24 December 2026 release. This change holds the whole design, including the slices that follow it.

## What Changes

In the release slice (PR A, then PR B):

- **BREAKING** Every new game gets its own ID and its own save. The shells no longer write to one fixed ID.
- The existing save becomes the player's first town. It is moved, never rewritten.
- "Your Towns" on the title screen lists and opens every town.
- Autosave runs through one writer that drops older snapshots, never replaces a save from a newer app version, and saves when a Mac window closes.

After the release:

- The player is told when a backup was loaded, and when a save fails on the way out of a game.
- Towns get names the player can change, and the list shows the scenario or chapter each one belongs to.
- The player can delete a town after confirming.
- The player can go back to earlier saves of a town. An earlier save opens as a new town, so nothing is replaced.
- **BREAKING** iCloud sync on Apple TV keeps both towns when two devices changed the same one. The prompt that made the player give one up goes away.
- Autosave turns on for Apple TV, with a limit on uploads.
- Your Towns gets a split view with details on iPad and Mac.

Not in this change: iCloud saves on iPhone, iPad and Mac, sharing towns, and a limit on the number of towns.

## Capabilities

### New Capabilities

- `saved-towns`: the player's list of towns, with names, origins, deletion and earlier saves.

### Modified Capabilities

- `persistence-save-load`: one save per game, the move of the old save, the write order, reporting a loaded backup, and earlier saves.
- `icloud-sync`: keep both towns on a conflict, sync deletions and names, and limit uploads.
- `platform-shells`: failed saves on quitting to the title.

The autosave requirements stay in `add-autosave`, which PR B updates.

## Impact

- **CityPersistence:** `SaveStore`, `FileWriter`, `Autosave`, new town info and earlier-save files, `CloudKitSchema.md`.
- **CityUI:** `GameSession`, `TitleScreenViewModel`, the Your Towns views, the pause menu, the String Catalog in English and German.
- **Apps:** the three shells, `AutosaveHub`, `TVSaveSync`.
- **design/web:** `SavedTowns`, `TitleScreen`, `PauseMenu`, `SessionBanner`.
- **CityCore:** no change. The simulation stays framework-free and deterministic, and `SaveFile.currentVersion` stays 12.
- **CloudKit:** new record fields. They must be in the schema before it is deployed to production (#68).
- No new build tools or dependencies.
