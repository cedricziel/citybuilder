## ADDED Requirements

### Requirement: Autosave triggers and feedback
The iPhone, iPad and Mac shells SHALL request the autosaves of `persistence-save-load`. The pause menu SHALL show "Autosaved <how long ago>" ("Automatisch gespeichert: <vor wie langer Zeit>") once the game has autosaved. A failed autosave SHALL show the session banner "Autosave failed" ("Automatisches Speichern fehlgeschlagen"). No new panel or setting is added.

#### Scenario: Pause menu says when
- **WHEN** the game autosaved 20 seconds ago and the pause menu opens
- **THEN** it shows "Autosaved now"

#### Scenario: Failure uses the banner
- **WHEN** an autosave fails
- **THEN** the session banner shows "Autosave failed"

### Requirement: The Mac has one window that saves and quits
The Mac app SHALL have one window, with no New Window command. Closing it SHALL quit the app, and terminating SHALL save the game, except after Quit Without Saving.

#### Scenario: Closing the Mac window saves and quits
- **WHEN** the Mac player closes the game window
- **THEN** the town is saved and the app quits

#### Scenario: Quit without saving is honoured
- **WHEN** the Mac player chooses Quit Without Saving
- **THEN** no autosave is written at termination

### Requirement: Apple TV does not autosave yet
Apple TV SHALL NOT autosave until its iCloud sync handles it. Its manual saves SHALL upload as before.

#### Scenario: Apple TV does not autosave
- **WHEN** the Apple TV app goes to the background during a game
- **THEN** no file is written
