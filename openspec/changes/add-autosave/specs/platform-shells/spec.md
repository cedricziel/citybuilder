## ADDED Requirements

### Requirement: Autosave triggers and feedback
The iPhone, iPad and Mac shells SHALL request the autosaves of `persistence-save-load`. The pause menu SHALL show "Autosaved <how long ago>" ("Automatisch gespeichert: <vor wie langer Zeit>") once the game has autosaved. No new panel or setting is added.

#### Scenario: Pause menu says when
- **WHEN** the game autosaved 20 seconds ago and the pause menu opens
- **THEN** it shows "Autosaved now"

### Requirement: A failed autosave shows a banner
A failed autosave SHALL show the session banner "Autosave failed" ("Automatisches Speichern fehlgeschlagen"), which SHALL NOT claim a last save for a town that has none. Failures in a row SHALL be announced once, and again after three minutes or after a save that worked.

#### Scenario: Failure uses the banner
- **WHEN** an autosave fails
- **THEN** the session banner shows "Autosave failed"

#### Scenario: Saving keeps failing
- **WHEN** autosaves keep failing
- **THEN** the banner shows once, and again three minutes later

#### Scenario: Failing again after a save
- **WHEN** a save works and a later autosave fails
- **THEN** the banner shows again

#### Scenario: Town never saved
- **WHEN** the first autosave of a new town fails
- **THEN** the banner says the town isn't saved yet

### Requirement: The Mac has one window that saves and quits
The Mac app SHALL have one game window, with no New Window command. Closing it and terminating SHALL each save the game, except after Quit Without Saving. The app SHALL quit when its last window closes.

#### Scenario: Closing the Mac window saves and quits
- **WHEN** the Mac player closes the game window with no other window open
- **THEN** the town is saved and the app quits

#### Scenario: Closing the game window with Settings open
- **WHEN** the Mac player closes the game window while Settings is open
- **THEN** the town is saved

#### Scenario: Quit without saving is honoured
- **WHEN** the Mac player chooses Quit Without Saving
- **THEN** no autosave is written at termination

### Requirement: A title screen ends a game left behind
A title screen that comes on screen SHALL save and end a game still held from before it reads the saves, so Continue never opens an older state of that town.

#### Scenario: A game left by a closed window
- **WHEN** a town was saved at one tick, played further and left without being ended, and a title screen appears
- **THEN** Continue opens the town at the later tick

### Requirement: iPhone and iPad save when the app goes away
The iPhone and iPad app SHALL save the game when it goes to the background, and when it is told it will terminate. It SHALL NOT save on turning inactive.

#### Scenario: Swiped away in the app switcher
- **WHEN** the app terminates without having gone to the background
- **THEN** the town is saved

### Requirement: Leaving a lost town keeps its last live save
Quit to Title, from the pause menu or the win sheet, and back to chapters SHALL NOT save a bankrupt town or a lost scenario.

#### Scenario: Quit to Title after bankruptcy
- **WHEN** the player chooses Quit to Title in a bankrupt town
- **THEN** the town's save still holds its last live state

### Requirement: A failed save on the way out keeps the game open
When the save on the way out of a town that is not lost fails, the game SHALL stay open. Quit to Title in the pause menu SHALL then ask, offering Stay and Quit Anyway; this replaces the earlier rule that a failed save never blocks the title. The win sheet, Next chapter and back to chapters SHALL show "Couldn't save".

#### Scenario: Full disk on Quit to Title
- **WHEN** the player chooses Quit to Title and the save fails
- **THEN** the game stays open until the player picks Quit Anyway

#### Scenario: Full disk on Next chapter
- **WHEN** the player picks the next chapter on the ending card and the save fails
- **THEN** the won town stays open

### Requirement: Apple TV does not autosave yet
Apple TV SHALL NOT autosave until its iCloud sync handles it. Its manual saves SHALL upload as before.

#### Scenario: Apple TV does not autosave
- **WHEN** the Apple TV app goes to the background during a game
- **THEN** no file is written
