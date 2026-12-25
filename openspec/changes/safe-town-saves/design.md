# Design

## Context

- Saves are `saves/<UUID>.json`. `listSaves` reads only files in that folder whose name is a UUID, so old builds ignore subfolders and other extensions.
- An old build's Continue opens the newest save of any ID, but always writes to the legacy ID `00000000-0000-0000-0000-000000000001`.
- `World` knows its campaign chapter, but not its scenario, and it has no name.
- Only Apple TV syncs saves. Its local copies live in Caches, which the system can purge, so iCloud holds the lasting copy. `TVSaveSync` writes save files directly, outside the store's lock. The release workflow has never built the TV app.
- PR A and PR B are specified in [`release-slice.md`](release-slice.md), which is the reference for both. This document covers why they look that way, and everything after them.
- Canvas: https://claude.ai/artifact/U3mvsdmcmbfF5fFBEKjNxF. Option A, a list of towns, is recommended. Its first step is approved.

## Goals / Non-Goals

**Goals**

- No save, sync or update replaces or removes a town the player didn't choose to remove.
- A player who returns to an older build, then updates again, still has every town.
- When something goes wrong, the player is told what happened and what they are playing.
- Every slice ships alone and stays under about 500 lines.

**Non-Goals**

- iCloud saves on iPhone, iPad and Mac. That needs its own change once #68 is done. D9 to D12 are written so it can reuse them.
- A limit on towns, or automatic cleanup.
- Merging two versions of one town.

## Decisions

### D1. One ID per game, held by the session

`GameSession.gameID` starts as a new UUID, and only opening a save changes it. A missed call site therefore creates an extra town, never a lost one. Rejected: several numbered slots, because the player has to choose which to replace; and an ID inside `World`, because the simulation has no use for it and it would change the save format.

### D2. The old save is renamed, not converted

A rename in the same folder can't leave half a file, and it keeps the date Continue sorts by. It also empties the legacy slot, so an older build writing there replaces nothing. Rejected: leaving it in place, because an older build would then write a different town over it. On Apple TV the old ID stays, because iCloud has a record with that ID and would bring it back.

### D3. One writer, ordered by tickets

All writes in the store share one lock, and each carries a ticket taken with its snapshot. The store drops a write older than the last one for that game. Rejected: comparing ticks, because a town opened from an older save has lower ticks but is newer; and comparing dates, because the clock can move.

`retire(gameID)` drops every ticket taken so far for a game. Deletion (D7) and sync (D10) use it, so a late autosave can't bring back a deleted file or write over a downloaded one.

### D4. Loading says where the town came from

`load` returns the world and its source: the save, or a backup with its date. When it is a backup, the game shows a banner: "The latest save of Lindenau was damaged. You are playing from the save before it." The damaged file is moved to `<UUID>.json.damaged` before the next save replaces it, and only the newest one is kept. Rejected: asking before loading the backup, because there is no better choice to offer.

A save from a newer version is not damaged. It never falls back, and its row says "Update the game to open this town".

### D5. A failed save on the way out is shown

Quit to Title ignores a failed save today. It will ask: "The town couldn't be saved. Quit anyway and lose your unsaved progress?" with Stay as the default. This replaces the old rule that a failed save never blocks quitting, which made sense only while failure was harmless.

### D6. Names and origins live beside the save

`saves/info/<UUID>.json` holds the player's name for the town (absent until it is renamed), a default name, the origin (free play, scenario ID or chapter ID), the creation date, and a cached summary: age, year, residents, result, and how many of the goals the win needs are met. It also holds the size and date of the save the summary describes. If they don't match, the save is read again, and the two names, the origin and the creation date carry over.

- The save is written first, then the info. A failed info write never fails a save.
- A missing or damaged info file is rebuilt from the save. The town is never hidden. A lost scenario origin falls back to free play. A chapter can still be read from the world.
- Rename touches only the info file, so it doesn't change what Continue opens. That also lets a town that can't be opened be renamed. It needs a stored info file, so a town without one offers no rename.
- Rename edits the file's JSON in place, so fields written by a newer version survive.
- Only the player's own name is stored. The original name, typed or left by an empty field, is stored as no name, so the town keeps following its title.
- Only a scenario has to be passed in when a town starts. The store holds it until the first save.

**Default names.** A stable hash of the town's ID picks one of 64 invented names, the same in every language and none of them an island's. A new town gets an ID whose name no other town has, so a lost info file gets the same name back without looking at any other town.

- Towns from before this may point at the same name. The lowest ID keeps it and the others take the next free one, then "Name 2" once the list is used up. Towns that need a name are named together, so the order they are read in doesn't matter.
- A player's names don't count here, so renaming one town never moves another's name.
- One exception: a town that had to step past a name can get that name if its info is lost after the other town was deleted.

**Scenario and chapter towns** show their translated title until the player renames them. Replayed ones are numbered when the list is shown, by creation date, counting only those still without a name of their own. Deleting an earlier one renumbers the later ones.

**A player's name can be lost.** It is only in the info file, because the save doesn't hold it, and we accept losing it with that file. Writes are atomic, so a crash can't leave half a file, and what would be lost is a name, not play.

**Over iCloud.** Until M7 only the save syncs, which is on Apple TV. A second device derives the same default name from the same ID, doesn't show the rename, and lists a scenario town under free play. The system can also purge the info with the save, and until M7 that loses a rename. From M7 the record carries the name, default name and origin (D11): a second device shows them, and a device that lost its info takes them back from the record. A rebuilt info has no rename date, so it never wins over a rename.

Rejected: fields in `SaveFile`, because a rename would rewrite the town and move it to the top of the list, and the save format would change; one index file for all towns, because one damaged file would then affect every town; and a second copy of the name beside the first, because the same purge or disk fault takes both.

### D7. Deleting is permanent and needs a confirmation

The confirmation names the town and says it can't be undone. The steps are: retire the ID, remove earlier saves and backups, remove the info, and remove the save last. If a step fails or the app is closed, the town is still listed and can be deleted again; after a failed step the info is written back, so the town keeps its name. A deleted ID takes no more writes, so a game still held cannot save its town back.

Rejected: a "recently deleted" folder. It adds a screen, a cleanup timer and a sync state to protect against a tap the player has already confirmed. The title screen is the only place to delete, so the town in play can't be deleted.

### D8. Earlier saves open as new towns

Each town keeps at most five older files:

| Kept | Where | When it is replaced |
|---|---|---|
| The save before the current one | `<UUID>.json.bak` | Every save, by hand or by itself, that follows a readable save from another tick |
| Three checkpoints | `saves/earlier/<UUID>/` | One is added when the newest is at least ten minutes old, and the oldest is dropped |
| The start of this session | `saves/earlier/<UUID>/start.json` | When the town is opened again |

- A lost or bankrupt town adds no checkpoint, so the saves from before the loss stay. Opening it keeps the older session start too.
- Checkpoints and the session start are clones of the finished file, made off the caller's thread: nothing is encoded again, and a failed copy is only a missing earlier save.
- On a full disk, earlier saves of any town are removed, oldest first, until the current save fits. The newest one that opens stays when its town's save and backup are both damaged. A town made from an earlier save gives up none of them and fails instead.
- Opening an earlier save copies it to a new ID, with "(earlier)" added to the name. The current town stays as it is. Rejected: replacing the current town, because that would be a save replacing a save.
- A town has at most seven save files: the save, the backup, the last damaged one, three checkpoints and the session start. For a large archipelago save of about 1.4 MB that is under 10 MB a town.

### D9. Sync writes through the store

`TVSaveSync` stops writing files itself. It uses the store's lock and `retire`, so it can't collide with an autosave. "Changed since the last sync" compares a digest of the file with the digest recorded at the last sync, not dates.

### D10. A conflict keeps both towns

| Local since last sync | iCloud since last sync | Result |
|---|---|---|
| Unchanged | Changed | Download. The replaced local file becomes the backup. No prompt. |
| Changed | Unchanged | Upload |
| Changed | Changed | iCloud keeps the ID. The local town moves to a new ID and both are listed. A banner says so. |

- The new ID is derived from the old ID and the digest of the local file. If the app stops halfway, the next launch reaches the same ID and doesn't add a third town.
- The local copy is written under its new ID before the download replaces the old file.
- If the town is being played, the session moves to the new ID on the main actor, the old ID is retired, and only then is the iCloud version downloaded. Play is not interrupted.
- Uploads are conditional on the record's change tag. A rejected upload is handled as "both changed".

Rejected: the current prompt with two choices, because either choice destroys a town and the player can't see which is better.

**The second town's name** is the first one's with the next free number: "Saltmere 2". A town already called "Saltmere 2" gives "Saltmere 3". A scenario or chapter town with no name of its own takes none, because the list numbers those. Rejected: "Saltmere (this Apple TV)", which is wrong on the other Apple TV once names sync.

**The banner** ([canvas](https://claude.ai/artifact/USdzSZxYsiy45SjdQRCuSf), option A) sits over the title screen with one OK button.

- OK takes the focus, but a press already under way for Continue doesn't close the banner unread. Closing it focuses Continue.
- Several towns in conflict get one banner: "3 towns are kept twice".
- During play it takes no focus and goes after 10 seconds. A player who didn't see it for that long sees it once more on the title screen.
- VoiceOver reads it in both places.

### D11. Names and deletions sync with the record

The record gains `name`, `renamedAt`, `defaultName`, `origin` and `deletedAt`. The later rename wins.

- `defaultName` is in the record because a kept town's "Saltmere 2" is its default name. Without the field, another Apple TV would derive an unrelated name from the copy's ID.
- The record has no `summary`. Every Apple TV downloads the save and reads the summary from it, so the field would have no reader, and a production record type keeps its fields for good.
- A rename changes the record, not the save. A changed record whose save is the one last synced is therefore not a conflict, and the local save and backup stay as they are.

A deletion sets `deletedAt` and removes the body, conditional on the change tag. The marker is needed because another Apple TV with a local copy would otherwise upload the town again. If another device played the town after the deleting device last synced it, the deletion is dropped and the town comes back. A device that has unsynced play on a deleted town uploads it, which clears the marker. A deletion made offline waits in the pending list.

A device carries out another's deletion only at launch, so a town being played stays, and its next save brings it back.

The next save writes 1 January 1970 as `deletedAt` rather than removing the field, which the server may not do for a field the save never fetched. An upload whose saved record still carries a deletion date counts as failed: taken as synced, the next launch would delete the town.

A missing local file never counts as a deletion, because the system purges Caches.

iCloud keeps only the latest save of each town. Earlier saves stay on the device and can be purged on Apple TV.

### D12. Apple TV uploads are limited

An autosave uploads at most once every five minutes per town. Leaving the foreground, a manual save and leaving a game upload at once. Leaving the foreground asks the system for background time. If it runs out, the upload stays pending and runs at the next launch. The five minutes is a starting value: check it on a device.

The limit is kept in memory: after a launch the first upload goes at once. It counts from the last upload that went through, so a failed one doesn't delay the next try. A held autosave stays on the pending list, which skips it until the interval has passed. A conflict is found at an upload, so play in a town another Apple TV changed can go on for those five minutes before it moves to a copy.

The app shell tells the two kinds of save apart. It reports an autosave made during play as one that may wait, and every other save as one that may not. Leaving the foreground or the game reports a town with a waiting autosave again, because nothing new may be left to write. Leaving the foreground also asks for background time, since tvOS suspends the app soon after.

If Caches is purged before a pending upload finishes, the play since the last upload is lost. That is the remaining risk on Apple TV, and the reason leaving the foreground doesn't wait for the interval.

### Determinism

The simulation doesn't change. IDs, names, dates and tickets are created outside `World`, so the same seed and inputs still give the same world.

## Risks / Trade-offs

- [The list grows without limit] → Delete, in M5. Never remove a town automatically.
- [A disk fills up with saves] → A failed save keeps the old file and is shown to the player (D5).
- [An older build changes a town whose info is newer] → The size and date check rebuilds the summary.
- [Keeping both towns adds towns when two Apple TVs are used offline] → The second one is named after the first, and the player can delete it.
- [The CloudKit schema goes to production before the new fields are added] → Update `CloudKitSchema.md` in M7, before #68 is done. Fields can be added later, but a production record type can't be removed.
- [`add-tvos-port` says every save uploads as soon as it is written, and that conflicts are last-write-wins] → M7 and M8 update that change before it is archived.
- [Decoding many large saves is slow] → Cached summaries, in M4.
