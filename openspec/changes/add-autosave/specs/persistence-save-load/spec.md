## MODIFIED Requirements

### Requirement: Autosave
The game SHALL autosave into its own save when the app leaves the foreground or is about to terminate, at a season change 120 seconds or more after the last save attempt, and after five minutes of wall-clock play since it. The triggers SHALL live outside the simulation, which MUST NOT read the wall clock.

#### Scenario: Autosave on backgrounding
- **WHEN** the app transitions from active to background
- **THEN** an autosave is requested for the current game before suspension

#### Scenario: Season change saves
- **WHEN** a played town crosses into a new season at least 120 seconds after the last save attempt
- **THEN** its save holds that town

#### Scenario: Season change soon after a save is skipped
- **WHEN** a season changes 60 seconds after the last save
- **THEN** no file is written

#### Scenario: Interval saves after five minutes
- **WHEN** 299 seconds pass, then one more, while the game steps
- **THEN** no autosave runs at 299 seconds and one runs at 300

### Requirement: Atomic write
Writing a save SHALL be atomic: failures during write MUST NOT corrupt the previous save. Implementation MUST write to a temporary file and replace the destination in one step (no remove-then-move), and MUST remove its temporary file on failure.

#### Scenario: Crash mid-save preserves previous save
- **WHEN** the process is terminated during a save write
- **THEN** the previous save file at the destination remains intact and loadable

#### Scenario: Failed write leaves the old file
- **WHEN** the temporary file cannot be written
- **THEN** the destination still holds its previous content

## ADDED Requirements

### Requirement: An autosave writes only its own game
The save's ID SHALL be read with each snapshot, and an autosave MUST NOT write any other game's save. Leaving a game SHALL write its last state before the game ends, and a manual save SHALL count as the last save.

#### Scenario: Each town keeps its own save
- **WHEN** town A is saved, town B is started and autosaved twice
- **THEN** town A's save is unchanged

#### Scenario: Leaving a game saves it
- **WHEN** the player leaves a game that has changed since its last save
- **THEN** its last state is written before the game ends

#### Scenario: Unchanged town is not rewritten
- **WHEN** a trigger fires and the town's tick equals the last autosaved tick
- **THEN** no file is written

### Requirement: Autosave writes without stalling the game
The snapshot SHALL be taken on the main actor; encoding and writing SHALL run off it on a serial queue. A trigger that arrives while a write runs SHALL coalesce into at most one further write with a fresh snapshot. Leaving the foreground SHALL write before it returns.

#### Scenario: Triggers coalesce
- **WHEN** three triggers arrive while an autosave is being written
- **THEN** exactly one more autosave follows, with the newest snapshot, and no two writes overlap

#### Scenario: Leaving the foreground has written
- **WHEN** the app leaves the foreground
- **THEN** the save holds the current town before the request returns

### Requirement: Autosave skips what must not be saved
An autosave SHALL NOT run for a town that has not yet ticked, a bankrupt town, a lost scenario, or a UI-test seeded launch.

#### Scenario: Finished games are not autosaved
- **WHEN** a trigger fires for a bankrupt town, a lost scenario, an unplayed town or a seeded UI-test world
- **THEN** no file is written and the save is unchanged

### Requirement: A failed autosave is reported and harmless
A failed autosave MUST leave the previous save and backup unchanged and SHALL be reported to the player. The result of a snapshot older than one already reported MUST NOT be.

#### Scenario: Failed autosave keeps the old save
- **WHEN** an autosave write fails
- **THEN** the previous save file is byte-identical, the failure is reported, and the next trigger tries again

### Requirement: A save never goes back
All writes of save files SHALL run one at a time, and the store MUST NOT replace a game's save with a snapshot older than the one it last wrote. A save from a newer app version MUST NOT be replaced by an autosave, a manual save or an iCloud restore.

#### Scenario: Older snapshot never wins
- **WHEN** a manual save is made while an autosave with an older snapshot is still being written
- **THEN** the save holds the manual save's town

#### Scenario: Newer version is kept
- **WHEN** a save was written by a newer app version and a save or autosave of that game is attempted
- **THEN** it fails with an unknown-version error and the file is unchanged

### Requirement: Autosave backup and load fallback
Once an autosave has replaced the save, the replaced one SHALL be kept as one backup file next to it (`<id>.json.bak`), but only when it decodes and is from another tick. Loading a game whose save is missing or does not decode SHALL load the backup instead when one exists and log that it did, and otherwise report the save's own error. The backup MUST NOT appear in the list of saves.

#### Scenario: Backup holds the previous autosave
- **WHEN** three autosaves run
- **THEN** the save holds the third and the backup holds the second

#### Scenario: One tick written twice
- **WHEN** an autosave writes the tick the save already holds
- **THEN** the backup still holds the earlier tick

#### Scenario: Corrupt save falls back
- **WHEN** the save file is corrupt and a backup exists
- **THEN** Continue loads the backup's town

#### Scenario: Corrupt save never replaces a good backup
- **WHEN** an autosave runs while the save file is corrupt
- **THEN** the backup still holds the earlier good town

#### Scenario: No backup, corrupt save
- **WHEN** the save file is corrupt and no backup exists
- **THEN** the load fails with the save's error

### Requirement: A save that may be good is never replaced by its backup
A save of an unknown version, or one that is there but cannot be read, SHALL fail to load without trying the backup, so an older town is never opened in its place and later written over it.

#### Scenario: Newer version does not fall back
- **WHEN** the save is from a newer app version and a backup exists
- **THEN** the load fails with the unknown-version error

#### Scenario: Unreadable save does not fall back
- **WHEN** the save exists but cannot be read
- **THEN** Continue says it couldn't open the town and no file is written

### Requirement: A failed Continue points to the other towns
When Continue cannot load the newest save and other towns are saved, the alert SHALL name Your Towns and offer to open it.

#### Scenario: Unreadable newest save
- **WHEN** the player picks Continue, the newest save does not load and a second save exists
- **THEN** the alert offers Your Towns
