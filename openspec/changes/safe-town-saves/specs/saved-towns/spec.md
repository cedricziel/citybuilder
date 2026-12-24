# Spec Delta

## Purpose

Lets the player see every town they have saved, open any of them, tell them apart by name and origin, go back to an earlier save, and remove a town on purpose. No action here removes or replaces a town the player did not confirm.

## ADDED Requirements

### Requirement: Your Towns lists every save

The title screen SHALL offer "Your Towns" when there is at least one save, so that a single town can be renamed or deleted there too. The list SHALL show every save, newest first, including a save that cannot be opened. Opening a town SHALL make later saves go to that same town. Listing MUST NOT change any save file.

#### Scenario: All towns are listed newest first

- **WHEN** the player has three saves and opens Your Towns
- **THEN** all three are listed, the most recently played first

#### Scenario: A single town is listed too

- **WHEN** the player has one save
- **THEN** the title screen shows Your Towns below Continue

#### Scenario: A damaged save stays listed

- **WHEN** a save and its backup cannot be decoded
- **THEN** its row is disabled, says "This town can't be opened", and the file is unchanged

#### Scenario: A newer save asks for an update

- **WHEN** a save was written by a newer app version
- **THEN** its row is disabled and says "Update the game to open this town"

### Requirement: Towns have names

Every town SHALL have a name. A new free-play town SHALL get a name from the built-in list that no other town uses, chosen by the town's ID so that it comes out the same when it is lost. A scenario or chapter town SHALL show its translated title until it is renamed; towns that share a title SHALL be numbered, not counting renamed ones.

#### Scenario: A new town gets an unused name

- **WHEN** the player starts a free-play game while other towns exist
- **THEN** the new town gets a name from the list that none of them has

### Requirement: A town can be renamed

The player SHALL be able to rename a town from its row's menu. A name MUST be trimmed of spaces and hold at most 24 characters as the player sees them; a long one wraps and is never cut off. An empty name SHALL bring back the town's original name, which the empty field shows. Renaming MUST NOT change the save file, the list's order or another town's name, apart from the numbers of towns that share a title. A town that can't be opened SHALL offer it when its details are stored.

#### Scenario: Renaming leaves the save alone

- **WHEN** the player renames an older town
- **THEN** the list shows the new name, the save file is byte-identical, and Continue still opens the most recently played town

#### Scenario: An empty name brings the original name back

- **WHEN** the player saves an empty field or only spaces for a renamed town
- **THEN** the town shows its original name again

#### Scenario: A name is trimmed and limited

- **WHEN** the player enters a longer name with spaces at its ends
- **THEN** the town takes its first 24 characters without those spaces

#### Scenario: The field stops at the limit

- **WHEN** the player types or pastes more than 24 characters
- **THEN** the field holds the first 24, and saving keeps what it shows

#### Scenario: A result stays whole beside the menu

- **WHEN** a won town's row is shown at iPhone SE width
- **THEN** "Won" shows in full on one line and the row keeps its height

#### Scenario: A town that cannot be opened is renamed

- **WHEN** the player renames a damaged town or one saved by a newer version, whose details are stored
- **THEN** the list shows the new name and the save file is byte-identical

### Requirement: Towns show where they came from

The list SHALL separate free play from campaigns and scenarios. A campaign or scenario town SHALL show the title of its chapter or scenario, and whether it was won or lost. A town whose origin was not recorded SHALL show its chapter when the save holds one, and otherwise appear under free play.

#### Scenario: A scenario town shows its scenario

- **WHEN** the player starts the Guild Town scenario, saves and opens Your Towns
- **THEN** the town is listed under campaigns and scenarios with the Guild Town title

#### Scenario: A lost chapter is marked

- **WHEN** a saved chapter has been lost
- **THEN** its row says so, and the town can still be opened

#### Scenario: A town from before origins existed

- **WHEN** a save has no recorded origin and no chapter
- **THEN** it is listed under free play

### Requirement: Town details are rebuilt from the save

Names, origins and summaries SHALL be stored apart from the save. A failure to write them MUST NOT fail the save. When they are missing, damaged or older than the save, the list SHALL rebuild them from the save, and MUST NOT hide the town.

#### Scenario: Lost details do not hide a town

- **WHEN** a town's details file is missing or damaged
- **THEN** the town is listed with the same default name as before and with details read from its save

#### Scenario: Stale details are refreshed

- **WHEN** an older build has written the save since the details were stored
- **THEN** the list shows the age, year and residents from the save, and keeps the player's name

### Requirement: Deleting a town is confirmed and complete

The player SHALL be able to delete a town from Your Towns after confirming a message that names the town and says it can't be undone. Deleting SHALL remove the save, its backups, its earlier saves and its details, and the save file MUST go last. No write of that town, requested before or after the deletion, MUST bring it back. The game MUST NOT delete a town in any other way.

#### Scenario: Cancelling keeps the town

- **WHEN** the player chooses Delete and then cancels
- **THEN** every file of the town is unchanged

#### Scenario: A confirmed deletion removes one town

- **WHEN** the player confirms deleting town A while town B exists
- **THEN** no file of A is left and every file of B is unchanged

#### Scenario: A late autosave does not restore a deleted town

- **WHEN** an autosave of town A was requested before A was deleted and runs after it
- **THEN** no save of A exists

#### Scenario: An interrupted deletion can be repeated

- **WHEN** a deletion fails after removing the backups
- **THEN** the town is still listed, the player is told, and deleting again completes

### Requirement: An earlier save opens as a new town

Your Towns SHALL list the earlier saves of a town that can be opened, newest first, with their times; a time that isn't today SHALL name the day. A save kept under two names SHALL be listed once. Opening one SHALL be confirmed, SHALL create a new town from it and MUST NOT change the current one. Apple TV offers no list yet.

#### Scenario: Going back keeps the current town

- **WHEN** the player opens a checkpoint of town A and saves
- **THEN** the list holds A with its latest save, and a new town made from the checkpoint

#### Scenario: Each save is listed once

- **WHEN** the previous save and a checkpoint hold the same moment
- **THEN** the list shows that moment once, and not at all when the town is still in it

#### Scenario: A damaged town offers its earlier saves

- **WHEN** a town's save and backup are damaged and an earlier save opens
- **THEN** its row offers the earlier saves, and a town with none offers nothing

### Requirement: A town made from an earlier save tells itself apart

The new town SHALL be named after the one it came from with "(earlier)" added, and a number from the second on. The name SHALL be shortened by whole characters, without a space left at its end, so that the suffix fits within the name limit.

#### Scenario: A second copy is numbered

- **WHEN** the player opens another earlier save of a town that has a copy
- **THEN** the second copy is named with the next number

#### Scenario: A long name keeps the suffix

- **WHEN** the town's name fills the limit
- **THEN** the copy's name is cut before the suffix and stays within the limit
