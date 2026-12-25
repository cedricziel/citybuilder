## MODIFIED Requirements

### Requirement: iCloud account not signed in

When no iCloud account is signed in, the system SHALL fall back to local-only persistence. On iPhone, iPad and Mac it SHALL surface a one-time non-blocking banner explaining sync is unavailable. On Apple TV, where local saves can be deleted by the system, it SHALL instead show a notice on the title screen that reads "Sign in to iCloud to keep your cities. Without it, Apple TV may delete your progress." The notice MUST stay for as long as no account is signed in, MUST NOT be dismissible, and MUST NOT block starting or loading a game.

#### Scenario: No iCloud account

- **WHEN** the app launches on iPhone, iPad or Mac and detects no signed-in iCloud account
- **THEN** the game runs in local-only mode and shows a dismissible "Sign in to iCloud to sync" banner

#### Scenario: No iCloud account on Apple TV shows the notice

- **WHEN** the Apple TV title screen is shown and no iCloud account is signed in
- **THEN** the title screen shows the iCloud notice and New Game is still enabled

## ADDED Requirements

### Requirement: Apple TV keeps saves in iCloud

On Apple TV, every save the game writes, manual or autosave, SHALL be uploaded through iCloud sync once iCloud is reachable: at once, except that autosaves made during play upload at most once every five minutes per town, as `safe-town-saves` says (`icloud-sync` / Apple TV limits autosave uploads). A save that could not be uploaded MUST be retried at the next save, at launch, and when the app becomes active. At launch, before the title screen lists saved games, the Apple TV app SHALL list the user's save records, download every game that has no local copy, and upload every game that has no remote copy. A game with both copies is compared and synced as `safe-town-saves` says (`icloud-sync` / A conflict keeps both towns, Names and deletions sync). A pending upload MUST NOT replace a record that changed since this device last synced it. The title screen MUST NOT start or continue a game until the launch listing and downloads have finished; uploads continue after that. Every iCloud call MUST give up after a time limit, so an unanswered call cannot hold the title screen. A local save written while its iCloud copy downloads MUST NOT be overwritten.

#### Scenario: Autosave on Apple TV is uploaded

- **WHEN** the Apple TV app autosaves game G, last uploaded more than five minutes ago, while iCloud is reachable
- **THEN** game G's save is uploaded

#### Scenario: Failed upload is retried at launch

- **WHEN** an upload of game G failed and the Apple TV app next launches with iCloud reachable
- **THEN** game G's save is uploaded

#### Scenario: Launch restores saves missing from caches

- **WHEN** the Apple TV app launches with no local saves and iCloud holds a save record for game G
- **THEN** game G is downloaded and is listed among the saved games before the title screen shows them

#### Scenario: Unanswered iCloud call does not hold the title screen

- **WHEN** the Apple TV app launches and iCloud does not answer the listing
- **THEN** the title screen enables Continue and New Game once the time limit passes

#### Scenario: Stale pending upload does not overwrite a newer iCloud save

- **WHEN** an Apple TV holds a pending upload of game G and another Apple TV has since uploaded a newer save of G
- **THEN** the newer iCloud save keeps game G, and the pending save becomes a second town
