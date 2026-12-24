# Spec Delta

## ADDED Requirements

### Requirement: Every game has its own save

Each new game, including a chapter, Retry and Next chapter, SHALL get a new game ID. Manual saves and autosaves SHALL write to the ID of the game being played. A save of one game MUST NOT replace a save of another.

#### Scenario: A new game leaves the old town alone

- **WHEN** town A is saved, a new game B starts, and B is saved twice
- **THEN** A's save is byte-identical and B has its own save

#### Scenario: Retry starts a new town

- **WHEN** the player retries a saved chapter and saves
- **THEN** both attempts have a save

### Requirement: The old single save becomes a town

On iPhone, iPad and Mac, launch SHALL move the save under the legacy ID, and its backup, to a new game ID by renaming the files. The move MUST NOT rewrite, parse or delete them. If the move fails, the save SHALL stay usable under its old ID. Apple TV SHALL keep the legacy ID.

#### Scenario: The old save is moved unchanged

- **WHEN** the app first launches with a legacy save
- **THEN** the save has a new ID, with the same bytes and the same date

#### Scenario: Returning to an older build loses nothing

- **WHEN** an older build writes the legacy slot after the move and the app is then updated again
- **THEN** both towns are listed

### Requirement: Saves of a game are written in order

All writes, loads and deletions of saves, including those made by sync, SHALL go through one lock. A write whose snapshot is older than the last one written for the same game MUST be dropped. A write MUST NOT replace a save from a newer app version.

#### Scenario: An older snapshot is dropped

- **WHEN** a snapshot from tick 5 is written after one from tick 25 of the same session
- **THEN** the save holds tick 25

#### Scenario: A newer version is never replaced

- **WHEN** the save of a game has an unknown newer version and an autosave of that game runs
- **THEN** the write fails and the save is byte-identical

### Requirement: Loading a backup is reported

When a damaged save makes the game load a backup, the player SHALL see a card that says an earlier save was loaded and when it was made: today or yesterday with the time, otherwise the date, in the player's language and clock. Without a date it SHALL say no time. The card SHALL hold the game until the player resumes, and resuming MUST NOT unpause a paused game. A deficit hint SHALL follow it, holding the game in turn. The card SHALL name the town.

#### Scenario: The player is told about the backup

- **WHEN** the player opens a town whose save is damaged and whose backup is good
- **THEN** the backup's town opens with a card that says so, and no time passes until the player resumes

#### Scenario: A backup of a town in debt shows two cards in turn

- **WHEN** the backup's town is in debt
- **THEN** the backup card shows first, the deficit hint after Resume, and time passes only once both are dismissed

#### Scenario: A normal load shows no banner

- **WHEN** the player opens a town whose save is good
- **THEN** no backup card appears

### Requirement: A damaged save is kept

The damaged file SHALL be kept until another save of that town is damaged. A save from a newer version MUST NOT be treated as damaged.

#### Scenario: The damaged file is kept

- **WHEN** that town is saved again
- **THEN** the save holds the new state and the damaged file still exists with its original bytes

### Requirement: Earlier saves are kept

For each town the game SHALL keep the save before the current one, up to three checkpoints at least ten minutes apart, and the save the current session started from. A lost or bankrupt town MUST NOT add or remove checkpoints. Earlier saves MUST NOT appear as towns of their own, in this build or in an older one.

#### Scenario: Checkpoints are spaced and limited

- **WHEN** a town is saved every two minutes for an hour
- **THEN** it has three checkpoints, each at least ten minutes from the next

#### Scenario: Losing keeps the saves from before

- **WHEN** a town goes bankrupt and is saved several times
- **THEN** its checkpoints are the ones from before the bankruptcy

#### Scenario: The start of the session is kept

- **WHEN** the player opens a town and plays for two hours
- **THEN** the save the session started from can still be opened

### Requirement: Keeping earlier saves never costs the current one

A save by hand SHALL keep the one before it as an autosave does. A save that cannot be decoded MUST NOT replace the backup. Keeping an earlier save MUST NOT delay or fail a save; on a full disk the current save wins, but the last copy of a town that still opens MUST NOT be removed. A town made from an earlier save MUST NOT remove any: when it doesn't fit, it fails and no town is added.

#### Scenario: A damaged save never replaces the backup

- **WHEN** a town whose save is damaged is saved, by hand or by itself
- **THEN** the backup is the one from before, and the damaged bytes are kept

#### Scenario: A full disk keeps the current save

- **WHEN** a save does not fit because the disk is full
- **THEN** the oldest earlier saves are removed until it does

#### Scenario: Opening on a full disk costs nothing

- **WHEN** the player opens an earlier save and the new town does not fit
- **THEN** every earlier save stays, no town is added and the player is told

#### Scenario: A full disk never takes a town's last readable copy

- **WHEN** a save does not fit and another town's save and backup are both damaged
- **THEN** that town keeps its newest earlier save that opens, even if the new save then fails
