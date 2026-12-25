# Spec Delta

## ADDED Requirements

### Requirement: A conflict keeps both towns

Sync SHALL compare the local save and the iCloud record of a game with their state at the last sync. When only one of them changed, sync SHALL use that one without asking. When both changed, the iCloud save SHALL keep the game ID, the local save SHALL become a new town with a new ID, and a banner SHALL say that both were kept. Repeating an interrupted conflict MUST NOT create another town. If the game is being played, play SHALL continue in the new town.

#### Scenario: An unchanged local copy follows iCloud

- **WHEN** the local save is as it was at the last sync and the iCloud record is newer
- **THEN** the iCloud save is downloaded without a prompt and the replaced local save is kept as the backup

#### Scenario: Both changed

- **WHEN** the local save and the iCloud record both changed since the last sync
- **THEN** two towns are listed, one with each state, and both are in iCloud

#### Scenario: An interrupted conflict adds one town

- **WHEN** the app stops after copying the local town and before downloading the iCloud one, and launches again
- **THEN** exactly two towns are listed

#### Scenario: A conflict during play

- **WHEN** an upload finds that another device changed the game being played
- **THEN** the session goes on under the new ID, its next save goes there, and the other device's save is unchanged

### Requirement: Names and deletions sync

A town's name, origin and deletion SHALL sync with its record. The later rename SHALL win.

The default name SHALL sync too, for a town kept twice. A rename alone MUST NOT count as a change of the save. A deletion SHALL leave a marker so that another device does not upload the town again. Play that the deleting device had not seen MUST win over the deletion. A missing local file MUST NOT be treated as a deletion.

#### Scenario: A rename alone

- **WHEN** Apple TV 1 renames a town and Apple TV 2, with an unchanged copy, syncs
- **THEN** Apple TV 2 shows the new name, and its save and backup are as they were

#### Scenario: Newer play keeps a name

- **WHEN** Apple TV 2 uploads newer play of a town that Apple TV 1 renamed after Apple TV 2 last synced it
- **THEN** the town keeps the new name and no second town is made

#### Scenario: The later rename wins

- **WHEN** both Apple TVs renamed a town and both have synced
- **THEN** both show the later name

#### Scenario: A deleted town goes away on the other device

- **WHEN** Apple TV 1 deletes a town and Apple TV 2, with an unchanged copy, syncs
- **THEN** the town is no longer listed on either

#### Scenario: Newer play wins over a deletion

- **WHEN** Apple TV 1 deletes a town that Apple TV 2 played and uploaded after Apple TV 1 last synced it
- **THEN** the town stays in iCloud with Apple TV 2's save

#### Scenario: A deletion during play

- **WHEN** Apple TV 1 deletes a town that Apple TV 2 is playing
- **THEN** play goes on, and Apple TV 2's next save brings the town back

#### Scenario: An offline deletion waits

- **WHEN** a town is deleted while iCloud is unreachable, and the app later launches with iCloud reachable
- **THEN** the town is not downloaded again and its record is marked as deleted

#### Scenario: Purged files are downloaded again

- **WHEN** the system removes the local saves on Apple TV
- **THEN** the next launch downloads every town and deletes none

### Requirement: Apple TV limits autosave uploads

On Apple TV, autosaves of one town SHALL upload at most once every five minutes. Leaving the foreground, a manual save and leaving a game SHALL upload the latest save at once. An upload that did not finish SHALL stay pending until it succeeds.

#### Scenario: Frequent autosaves upload once

- **WHEN** a town autosaves four times in five minutes
- **THEN** at most one autosave is uploaded in that time

#### Scenario: Leaving the foreground uploads at once

- **WHEN** the app leaves the foreground one minute after an upload, with a newer save
- **THEN** the newer save's upload starts without waiting for the interval

#### Scenario: An unfinished upload is retried

- **WHEN** background time ends before the upload finishes
- **THEN** the save is uploaded at the next launch with iCloud reachable

## MODIFIED Requirements

### Requirement: Sync never silently destroys data
No sync operation SHALL overwrite or delete a save without the resulting state being recoverable, except to carry out a deletion the player confirmed. A local save that sync replaces SHALL be kept as the town's backup.

#### Scenario: Previous local save recoverable
- **WHEN** a remote save replaces a local save during sync
- **THEN** the replaced local save is kept as that town's backup and can be opened

## REMOVED Requirements

### Requirement: Last-write-wins conflict policy v0

**Reason**: Either answer to the prompt replaced a town the player might want.

**Migration**: "A conflict keeps both towns" replaces it. A conflict that is waiting for an answer during the update is handled by the new rule at the next launch.
