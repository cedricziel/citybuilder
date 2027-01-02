# platform-shells Specification

## Purpose
TBD - created by archiving change add-mvp-foundation. Update Purpose after archive.

## Requirements

### Requirement: Universal Apple platform support
The product SHALL ship with native support for iPhone, iPad, and Mac from a single Xcode workspace. iPhone and iPad MUST share an iOS app target with adaptive layouts; Mac MUST be a native AppKit/SwiftUI target (not Mac Catalyst).

#### Scenario: Universal Purchase one buy
- **WHEN** a customer purchases the app on any supported platform
- **THEN** the purchase is honored on all three platforms via Universal Purchase

### Requirement: Adaptive HUD per idiom
The HUD SHALL adapt its layout to the shape of the screen on iPhone, iPad and Mac. When the view is wider than tall, the build controls MUST sit in a rail on the left edge; otherwise they MUST sit in a dock along the bottom edge. A status pill SHALL sit at the top center and the menu buttons (Goals, Research, Standings, Routes, Settings) at the top right; on a phone in portrait the menu buttons MUST fold into a single More menu. The HUD SHALL keep an 8 point margin inside the safe area on a phone and 16 points elsewhere. On a phone the rail SHALL hide its labels, the speed control SHALL be a single button and the status pill SHALL leave out the date. Layouts MUST share underlying SwiftUI views from `CityUI` and differ only in placement and chrome.

#### Scenario: iPad sidebar HUD
- **WHEN** the HUD lays out in a landscape view 1180 points wide and 820 points tall
- **THEN** the build controls are placed in the left rail with all three categories visible

#### Scenario: iPhone compact HUD
- **WHEN** the HUD lays out in a portrait view 390 points wide and 844 points tall
- **THEN** the build controls are placed in the bottom dock with the categories' drawers closed

#### Scenario: Phone portrait folds the menus
- **WHEN** the HUD layout is made for a phone in a portrait view and for a phone in a landscape view
- **THEN** the portrait layout folds the menu buttons into a More menu and the landscape layout does not

#### Scenario: Mac HUD with menu bar
- **WHEN** the app runs on Mac
- **THEN** primary actions are exposed both in the on-screen HUD and in the macOS menu bar

### Requirement: A narrow iPad window uses the iPhone layout
An iPad window narrower than 500 points SHALL lay out as an iPhone does: every rule that names iPhone applies to it, including the sheet heights, the first-run hint and the demolish question and road confirmation. An iPad window of 500 points or more, and an iPhone, SHALL NOT change. Resizing across that width MUST keep the armed tool, an open sheet or order board and a building waiting for confirmation, and MUST NOT place a building. An open drawer SHALL become the tray at the same category and back; an armed Road or Demolish SHALL instead stay and close the drawer, and no drawer SHALL open over a waiting building when the window widens. Choosing another kind for a waiting building ends when the window widens. With a hardware keyboard, 1, 2, 3, R and X SHALL keep working in the narrow window.

#### Scenario: A narrow iPad window takes the iPhone layout
- **WHEN** the HUD layout is made for an iPad view 499 points wide and for one 500 points wide
- **THEN** the first is the iPhone's layout and the second the iPad's

#### Scenario: An armed tool survives resizing
- **WHEN** an iPad window with a tool armed is narrowed below 500 points and widened again
- **THEN** the same tool is armed and nothing has been placed

#### Scenario: A waiting building survives resizing
- **WHEN** an iPad window with a building waiting for confirmation is narrowed below 500 points and widened again
- **THEN** the building waits on the same tile and has not been placed

#### Scenario: Widening ends choosing another building
- **WHEN** a narrow window is widened while the tray is open to choose another kind for a waiting building
- **THEN** the building keeps waiting and no drawer stays open for the choice

#### Scenario: Widening with a waiting building keeps the drawer closed
- **WHEN** a narrow window whose tray chose a waiting building is widened
- **THEN** the building keeps waiting and no drawer opens over it

#### Scenario: An open drawer becomes the tray
- **WHEN** an iPad window with a category's drawer open is narrowed below 500 points and widened again
- **THEN** the tray is open at that category while narrow and the drawer is open at it again afterwards

#### Scenario: A scrolled tray becomes that category's drawer
- **WHEN** a narrow window's tray is scrolled to another category and the window is widened
- **THEN** that category's drawer is open

#### Scenario: An open sheet survives resizing
- **WHEN** an iPad window with the pause menu, Statistics or the order board open is resized across 500 points
- **THEN** each is still open

#### Scenario: Demolish and hint rules follow the layout
- **WHEN** an iPad window is narrower than 500 points
- **THEN** road demolish asks first and the first-run hint names the Build button, and neither holds once it is widened

#### Scenario: The build keys work in a narrow window
- **WHEN** 1, 2, 3, R or X is pressed on a hardware keyboard in a narrow window
- **THEN** the category's tray opens or closes, or Road or Demolish is armed

### Requirement: An iPad window's controls stay clear
Where the system reports window controls in the top-leading corner of an iPad window of any width, the HUD SHALL start below them, and everything that keeps clear of the top bar (the order board, the minimap, the inspector callout and the placement buttons) SHALL move with it. Without reported controls, as in full screen, nothing SHALL move. On iPhone and iPad, while a building waits for confirmation, the First steps card SHALL show as its one-line capsule, so that it does not cover the building. On Apple TV the card SHALL stay open.

#### Scenario: The window's controls do not cover the top row
- **WHEN** the system reports window controls in the corner of an iPad window, narrow or wide
- **THEN** the HUD starts below them, and it does not move when none are reported

#### Scenario: What stands under the top bar moves with it
- **WHEN** an iPad window with window controls shows the order board
- **THEN** the board starts lower by the same room as the top bar

#### Scenario: A waiting building keeps First steps a capsule
- **WHEN** a narrow window with a waiting building is widened past the width where the card stands open
- **THEN** First steps stays its capsule, and opens again as a card once nothing waits

#### Scenario: Apple TV and the Mac keep First steps open while a building waits
- **WHEN** a building waits for confirmation in an Apple TV or a Mac layout
- **THEN** the First steps card stays as it was

### Requirement: A town hides the system status bar
On iPhone and iPad, the system status bar SHALL be hidden from the moment a town starts opening until the player is back on the title screen, also while a sheet or panel is open over the town, so that its clock never stands unreadable on snow and nothing moves when a panel opens or closes, or when the town appears. The title screen SHALL show it while no town is opening. The title's contents SHALL NOT move as the status bar leaves or returns. The system's own panels SHALL still open with a swipe from the top edge.

#### Scenario: A town that is opening hides the status bar
- **WHEN** a town loads under the title
- **THEN** the status bar is hidden, and the title's contents stay where they stood

#### Scenario: The title screen keeps the status bar
- **WHEN** the title screen is on screen with no town opening: at the start, after Quit to Title, or after a town failed to open
- **THEN** the status bar shows

#### Scenario: Quit to Title
- **WHEN** the player quits to the title while the status bar is still away
- **THEN** the title stands where it will stand once the status bar is back

### Requirement: Mac keyboard hotkeys
On Mac, the system SHALL provide keyboard hotkeys for primary actions including: open build menu, select road tool, demolish tool, pause/resume, save, load, and camera controls.

#### Scenario: Pause hotkey
- **WHEN** the player presses the configured pause hotkey on Mac
- **THEN** the simulation toggles between paused and running

### Requirement: Mac hover tooltips
On Mac (and on iPad with pointer support), hovering a tile or building SHALL show a contextual tooltip with relevant information after a short delay.

#### Scenario: Hover over building shows tooltip
- **WHEN** the pointer rests on a building for the configured tooltip delay
- **THEN** a tooltip appears showing the building's name, state, and key statistics

### Requirement: Apple Pencil precision on iPad
On iPad with an Apple Pencil, the system SHALL accept pencil input for tile selection and building placement. Where supported, pencil hover SHALL preview the placement before tap.

#### Scenario: Pencil hover preview
- **WHEN** the Pencil hovers over a tile with a building selected for placement
- **THEN** a translucent preview of the building's footprint is rendered at that tile

### Requirement: Continuity / Handoff
The app SHALL support Handoff so a game opened on one device advertises itself to other signed-in devices via NSUserActivity, enabling the player to continue on another device.

#### Scenario: iPad advertises game to Mac
- **WHEN** a game is open on iPad and the same Apple ID Mac is on the same network
- **THEN** the Mac shows a Handoff badge that opens the same game

### Requirement: Window management on Mac
On Mac, the simulation SHALL run in a window that can be resized and entered/exited fullscreen. The HUD layout MUST adapt to window size.

#### Scenario: Window resize relayouts HUD
- **WHEN** the user resizes the Mac window
- **THEN** the HUD relayouts within one frame to fit the new bounds

### Requirement: iPhone "compact play" defaults
On iPhone, the default UX SHALL bias toward short sessions: a new game starts zoomed out to 0.55 so the town center shows a third of the screen wide with open ground and the coast around it, tap-to-inspect with bottom sheets, hidden advanced controls behind a "More" menu. While a folded orders entry has an offer waiting, More MUST carry the offer mark and say to VoiceOver that an offer waits. Every other device SHALL start at zoom 1.0. Full functionality MUST remain reachable.

#### Scenario: iPhone short-session defaults
- **WHEN** the app launches on iPhone
- **THEN** the default camera zoom is lower than the iPad default and advanced controls are collapsed

#### Scenario: The phone's More marks a waiting offer
- **WHEN** an order offer waits and the orders entry is folded into More on a phone
- **THEN** More shows the offer mark and VoiceOver says that an offer waits

#### Scenario: A phone starts zoomed out
- **WHEN** a new game starts on a phone
- **THEN** the camera zoom is between 0.5 and 0.6

#### Scenario: Other devices keep the default zoom
- **WHEN** a new game starts on an iPad, a Mac or an Apple TV
- **THEN** the camera zoom is 1.0

#### Scenario: New game starts at the device zoom on the town center
- **WHEN** a new game starts at zoom 0.55
- **THEN** the camera still centers on the home town center

### Requirement: iOS audio session category

On iOS and iPadOS, the app SHALL configure the `AVAudioSession` shared instance to category `.playback` with the `.mixWithOthers` option. This category MUST play game audio regardless of the device's Silent Mode switch (a game the user explicitly launched should not be silenced by a system-level mute) while still allowing the user's own music (Apple Music, Spotify) to continue playing alongside.

The category MUST be configured before `AVAudioEngine()` is constructed — the engine's mandatory session association at attach/connect time fails (`-10879`) when no session is configured yet, leaving the engine in a degraded state.

(Earlier drafts used `.ambient`, which respects Silent Mode and therefore left muted iPads silent — the wrong default for a game.)

#### Scenario: Player's music keeps playing

- **WHEN** the user is playing Apple Music or Spotify and launches the game on iPhone or iPad
- **THEN** their music continues uninterrupted; if the in-game music plays, both mix

#### Scenario: Audio plays even with Silent Mode enabled

- **WHEN** the iPad's Silent Mode is on and the player launches the game
- **THEN** the game's music and SFX play normally — `.playback` overrides the silent-switch behavior

#### Scenario: Session category configured before AVAudioEngine construction

- **WHEN** the iOS app constructs `AudioStack` at launch
- **THEN** `AVAudioSession.sharedInstance().category` is `.playback` before `AVAudioEngine()` is called, and the engine's first start succeeds without `-10879`

### Requirement: iOS interruption handling

On iOS and iPadOS, the audio layer SHALL observe `AVAudioSession.interruptionNotification`. On an interruption-began notification, the engine MUST pause playback on all four buses. On an interruption-ended notification with the `shouldResume` option set, the engine MUST resume playback. The simulation tick loop MUST be unaffected — interruptions affect audio only.

#### Scenario: Phone call pauses audio

- **WHEN** a phone call begins while the iOS app is in the foreground
- **THEN** the audio engine pauses within one render cycle, and the simulation tick continues advancing without interruption

#### Scenario: Phone call ends resumes audio

- **WHEN** the phone call ends and `AVAudioSession` posts an `interruptionEnded` with `shouldResume`
- **THEN** the audio engine resumes playback

### Requirement: macOS audio session no-op

On macOS, no `AVAudioSession` configuration SHALL be required or attempted. The audio engine MUST function correctly on macOS using `AVAudioEngine` alone. Interruption-handling code paths MUST be compiled out (or no-op) on macOS targets.

#### Scenario: Mac build links without AudioSession

- **WHEN** the `CitybuilderMac` target is compiled
- **THEN** no reference to `AVAudioSession` is emitted in the macOS binary

### Requirement: Settings exposes audio sliders

The platform Settings surface SHALL expose a music-volume slider, an SFX-volume slider (each 0.0–1.0), and a master-mute toggle. The settings panel MUST also expose a "Credits & Licenses" entry that opens `CreditsView`.

#### Scenario: Settings has audio sliders

- **WHEN** the user opens Settings on any platform
- **THEN** music-volume, SFX-volume, and mute controls are visible

#### Scenario: Settings exposes credits

- **WHEN** the user opens Settings on any platform
- **THEN** a "Credits & Licenses" row is visible and tappable

### Requirement: Placement bar on iPhone

While a building waits for confirmation on an iPhone, one placement bar SHALL replace the build rail or dock, the tool strip and, in landscape, the minimap. It SHALL show the building's picture, name, price and materials, then a cancel button and a confirm button. A material the island holds too little of SHALL read in red as "4 of 6". The bar SHALL lie along the bottom edge in portrait and 372 points wide in the bottom trailing corner in landscape, 8 points inside the safe area.

While the site is refused, the reason SHALL sit on top of the bar and grow upwards, so the buttons never move, and the confirm button SHALL look disabled yet stay tappable. The bar replaces the rejection banner and the buttons beside the ghost. Both buttons MUST be at least 44 × 44 points with 8 points between them.

For 0.35 seconds after the bar appears or leaves, the bottom edge MUST ignore taps. Where the confirm and cancel buttons were, and 12 points around them, taps MUST be swallowed for 1 second after the bar leaves, and a swallowed tap SHALL start that second again, so a second tap cannot arm Demolish or Road. The rest of the build controls work after 0.35 seconds, a new pending placement frees those places at once, and VoiceOver is not shielded. When the bar would cover the ghost or its arrows, the camera SHALL move so both stay visible, over 0.3 seconds, or at once with Reduce Motion. The bars SHALL slide and fade, or only fade with Reduce Motion.

After the phone turns while a placement is pending, the camera MUST move so the ghost and its arrows lie below the top bar, inside the safe area and clear of the bar, wherever the ghost ended up. A pan by hand SHALL stay, even when it took the ghost off screen.

VoiceOver SHALL read the building with its price and materials as one element with Place and Cancel actions, and SHALL announce the reason a site is refused. iPad, Mac and Apple TV keep their controls.

#### Scenario: The buttons stay put when the reason appears

- **WHEN** the bar is laid out with and without a refusal reason on a 375 × 667, 402 × 874, 874 × 402 or 667 × 375 screen
- **THEN** cancel and confirm have the same frames, at least 44 × 44 points and 8 points apart, inside the safe area

#### Scenario: Missing materials read as have of need

- **WHEN** a warehouse waits on an island that holds no planks
- **THEN** the bar reads "0 of 6" for the planks, marked short, and names the shortfall as its reason

#### Scenario: Confirm on a refused site keeps the ghost

- **WHEN** the player taps confirm on a site they cannot pay for
- **THEN** the ghost stays, no command is enqueued and the refusal is given again

#### Scenario: A second tap right after the swap does nothing

- **WHEN** a button on the bar is tapped 0.34 seconds after it appeared
- **THEN** nothing is placed or cancelled, and a tap 0.36 seconds after it appeared works

#### Scenario: A second tap where confirm was is swallowed

- **WHEN** the player taps confirm or cancel and taps the same place 0.45 or 0.7 seconds later
- **THEN** no build tool is armed by it, while another build button tapped 0.4 seconds after the bar left works

#### Scenario: The map moves a covered ghost above the bar

- **WHEN** a pending ghost lies where the bar covers it
- **THEN** the camera moves until the ghost and its arrows are clear of the bar

#### Scenario: Turning the phone brings a ghost back from any edge

- **WHEN** the phone turns, either way, and the pending ghost would lie past an edge of the new screen
- **THEN** the camera moves until the ghost and its arrows are fully in the visible area, clear of the bar

### Requirement: Placement rejection feedback

When a placement attempt is rejected, the HUD SHALL show a transient message that names the rejection reason in player language, except where the iPhone's placement bar already shows it. The message MUST stay visible for 2.5 seconds, and a newer rejection MUST replace an older one. Shortfall messages MUST list each missing good and its quantity.

#### Scenario: Material shortfall message names the missing goods

- **WHEN** a house placement is rejected with `insufficientMaterials([.planks: 2])`
- **THEN** the HUD message reads "Needs 2 more planks"

#### Scenario: Occupied tile message

- **WHEN** a placement is rejected with `tileOccupied`
- **THEN** the HUD message reads "Tile occupied"

#### Scenario: Rejection message expires

- **WHEN** 2.5 seconds pass after a rejection message appears and no new rejection occurs
- **THEN** the HUD shows no rejection message

### Requirement: HUD good icons load from the bundled atlas

The HUD stocks row SHALL show each good's pixel-art icon, resolved from the compiled `Icons` texture atlas in the app bundle. The SF Symbol fallback MUST appear only when a good has no entry in that atlas.

#### Scenario: Bundled good icon resolves from the compiled atlas

- **WHEN** the icon loader resolves `wood` against a bundle that contains a compiled `Icons` atlas with a `good-wood` texture
- **THEN** the loader reports the atlas as its origin, not the fallback

#### Scenario: Missing good icon falls back to the symbol

- **WHEN** the icon loader resolves a good that has no texture in the `Icons` atlas
- **THEN** the loader reports the fallback origin

### Requirement: Compact HUD labels stay on one line

On the compact (iPhone) idiom, HUD stat values, stat captions, and build-palette entry labels SHALL each render on a single line, and money values MUST use locale-grouped digits (for example "$1,000"). A label that does not fit MUST shrink or truncate, never wrap.

#### Scenario: Compact money value uses grouped digits

- **WHEN** the HUD formats a balance of 1000 for the compact idiom in the `en_US` locale
- **THEN** the text is "$1,000"

#### Scenario: Compact layout limits labels to one line

- **WHEN** the compact layout's label configuration is queried
- **THEN** stat values, stat captions, and palette labels each declare a line limit of 1

### Requirement: Build palette lists only player-buildable kinds

The build palette SHALL offer every building kind the player may place, and MUST NOT offer the town center, which world generation seeds for free.

#### Scenario: Palette omits the town center

- **WHEN** the build palette's kind list is queried
- **THEN** it contains house, farm and road, and does not contain the town center

### Requirement: Terrain rejection message

A placement rejected for missing required terrain SHALL show a message naming the terrain in player language.

#### Scenario: Mountain requirement message

- **WHEN** a placement is rejected with `needsTerrain(.mountain)`
- **THEN** the HUD message reads "Needs mountain ground"

### Requirement: Research panel

The HUD SHALL offer a research button that opens a panel listing every tech with its cost, progress, prerequisites, unlocked buildings and state (researched, available, locked). Choosing an available tech MUST issue the choose-research command.

#### Scenario: Research panel lists tech states

- **WHEN** the research panel model is built for a new game
- **THEN** Scholarship is listed as researched, Metallurgy as locked, and Milling, Mining and Seafaring as available

### Requirement: Locked palette entries

Build palette entries for buildings whose tech is not researched SHALL be marked locked, and a locked placement MUST show "Needs <Tech> research". A locked drawer tile SHALL read "Needs <Tech>" where an unlocked tile shows its cost.

#### Scenario: Locked placement message

- **WHEN** a placement is rejected with `locked(.mining)`
- **THEN** the HUD message reads "Needs Mining research"

#### Scenario: Locked drawer tile names its research

- **WHEN** the Gather drawer lists the mine before Mining is researched
- **THEN** the mine's tile reads "Needs Mining" in place of its cost, while the farm's tile shows "$60"

### Requirement: HUD shows the date

The HUD SHALL show the current season and year, such as "Spring 1200".

#### Scenario: HUD date text

- **WHEN** the HUD applies a snapshot dated autumn 1203
- **THEN** its date text is "Autumn 1203"

### Requirement: History events show a banner

When a history event fires, the game screen SHALL show a banner with the event's title and description for 60 ticks.

#### Scenario: Banner appears and expires

- **WHEN** a tick emits a trade caravan history event
- **THEN** the session exposes a banner titled "Trade caravan" for the next 60 ticks, and none after

### Requirement: New Game offers a culture

The New Game dialog SHALL let the player pick one of the four cultures, show a one-line description of the selected culture, default to Northern European, and create the world with the selected culture.

#### Scenario: Chosen culture reaches the world

- **WHEN** the player selects Middle Eastern and starts
- **THEN** the committed world's culture is Middle Eastern

#### Scenario: Cancel resets the culture

- **WHEN** the player selects East Asian and cancels
- **THEN** the dialog's culture is Northern European again

### Requirement: Inspector uses culture tier names

The inspector SHALL name a house's tier with the world culture's name for it.

#### Scenario: Mediterranean inspector

- **WHEN** the inspector shows a peasants-tier house in a Mediterranean world
- **THEN** its tier line reads "Tier: Plebeians"

### Requirement: New Game offers a starting age

The New Game dialog SHALL let the player pick one of the five ages, default to Medieval, reset to Medieval on cancel, and create the world in the selected age.

#### Scenario: Chosen age reaches the world

- **WHEN** the player selects Industrial and starts
- **THEN** the committed world's age is Industrial

### Requirement: Notices keep their width beside First steps

On an iPhone in portrait, a banner SHALL show at its normal width under the First steps card or capsule. Where the open card and the banner don't both fit above the thumb bar, the banner SHALL take the card's place while it shows. It MUST NOT cover the thumb bar. VoiceOver SHALL announce a banner when it shows.

#### Scenario: A notice goes under the open card
- **WHEN** an order offer lapses with the card open and room for both
- **THEN** the banner shows under the card at its normal width

#### Scenario: A notice takes the card's place
- **WHEN** a banner shows on a screen too short for both
- **THEN** the card is hidden until the banner has gone

### Requirement: Age changes show a banner

When the age advances, the game screen SHALL show a banner titled "The <Age> age begins" for 60 ticks.

#### Scenario: Medieval banner

- **WHEN** a tick emits `ageAdvanced(medieval)`
- **THEN** the session's banner title is "The Medieval age begins"

### Requirement: Palette hides obsolete buildings

The build palette SHALL leave out building kinds that are obsolete in the world.

#### Scenario: Quern house leaves the palette

- **WHEN** Milling is researched
- **THEN** the palette has no quern house entry

### Requirement: New Game offers difficulty and scenarios

The New Game dialog SHALL offer a Sandbox mode with a difficulty picker (default Normal) and a Scenario mode listing the built-in scenarios; starting creates the world from the selection.

#### Scenario: Scenario reaches the world

- **WHEN** the player picks Scenario mode, selects The Guild Town and starts
- **THEN** the committed world has The Guild Town's goals and Normal difficulty

#### Scenario: Sandbox difficulty reaches the world

- **WHEN** the player picks Hard in Sandbox mode and starts
- **THEN** the committed world is Hard with no goals

### Requirement: Goals panel and win sheet

In a scenario game the HUD SHALL offer a goals panel listing each goal with its progress, and winning SHALL show a "Scenario complete" sheet.

#### Scenario: Goal progress text

- **WHEN** the goals panel shows "40 residents" with 24 residents in the city
- **THEN** the row reads "Residents 24/40"

#### Scenario: Win sheet appears

- **WHEN** a tick emits `scenarioWon`
- **THEN** the session presents the win sheet

### Requirement: Inspector introduces residents

The inspector SHALL list up to three residents of a house with their tier and the house's wish.

#### Scenario: Resident line

- **WHEN** the inspector shows a peasants house whose wish is food
- **THEN** a line reads "<name> · Peasants · wants food"

### Requirement: Palette hides other cultures' buildings

The build palette SHALL leave out buildings tied to another culture.

#### Scenario: Mediterranean palette

- **WHEN** the palette is built for a Mediterranean world
- **THEN** it has a vineyard and a winery and no brewery, tea house or roastery

### Requirement: Signature inspector

The inspector SHALL show, for a monument, its stage out of 25 or "Complete: taxes +10%"; for a guild hall, how many workshops it speeds up; for a gallery, a "Commission art ($200)" button, disabled while a commission runs or the balance is below $200, and the time left of a running commission; for a steam engine and a power plant, whether it is fuelled and how many workshops and houses it affects. A house's inspector SHALL note when it is smoky, energised or inspired.

#### Scenario: Commission button

- **WHEN** the player selects a gallery with no commission and a balance of $500, and taps "Commission art ($200)"
- **THEN** a commission command for that gallery is enqueued, and the button is disabled once the commission runs

#### Scenario: Smoky house note

- **WHEN** the player selects a smoky merchant house
- **THEN** the inspector shows "Smoky: −2 residents"

### Requirement: Signature banners

The game SHALL show a banner for `monumentCompleted` ("The monument is complete"), `fuelRanOut` ("<Kind> is out of charcoal") and `commissionEnded` ("The gallery's commission has ended").

#### Scenario: Out of charcoal banner

- **WHEN** a tick's events include `fuelRanOut` for a steam engine
- **THEN** a banner reads "Steam engine is out of charcoal"

### Requirement: Culture signature inspector

The inspector SHALL show whether a culture signature building is served and how many buildings, houses or residents it affects. For a caravanserai it SHALL show an export picker listing "None" and every good except coffee in catalog order, the time to the next caravan and what the last caravan sold.

#### Scenario: Picking an export

- **WHEN** the player selects a caravanserai and picks bread in the export picker
- **THEN** a `setExport` command for that caravanserai with bread is enqueued

#### Scenario: Last caravan line

- **WHEN** the last caravan of the selected caravanserai sold 4 bread for $48
- **THEN** the inspector shows "Last caravan: 4 bread for $48"

### Requirement: Out-of-luxury banner

The `fuelRanOut` banner SHALL name the building's fuel good: "<Kind> is out of <good>".

#### Scenario: Forum out of wine

- **WHEN** a tick's events include `fuelRanOut` for a forum
- **THEN** a banner reads "Forum is out of wine"

### Requirement: New Game offers rival towns

In Sandbox mode with the Archipelago layout, the New Game dialog SHALL show a "Rival towns" toggle, on by default, and the committed world SHALL have rivals only when it is on. Selecting the Island Rivalry scenario SHALL set the layout to Archipelago and disable the layout picker.

#### Scenario: Toggle reaches the world

- **WHEN** the player picks Archipelago and Normal, turns "Rival towns" off and starts
- **THEN** the committed world has no rivals

#### Scenario: Island Rivalry locks the layout

- **WHEN** the player picks Scenario mode with Single Island selected and then selects Island Rivalry
- **THEN** the layout is Archipelago and the layout picker is disabled

### Requirement: New Game keeps Start on screen

On iOS, iPadOS and macOS, the New Game dialog SHALL keep Cancel and Start on screen at any height. While the form and the buttons fit, the buttons SHALL follow the form; otherwise the form SHALL scroll and the buttons SHALL stay at the bottom edge.

#### Scenario: Short screen keeps the buttons at the bottom

- **WHEN** the form is taller than the dialog, as on an iPhone SE
- **THEN** Cancel and Start sit at the bottom edge and the form scrolls above them

#### Scenario: Tall screen keeps the buttons below the form

- **WHEN** the form and the buttons fit in the dialog
- **THEN** the buttons sit directly below the last section

### Requirement: Standings panel

When the world has rivals, the HUD SHALL offer a standings panel listing each standing row with a colour swatch, name, population, age and wealth, with the player's row in bold. Without rivals the button SHALL be hidden.

#### Scenario: Standings row text

- **WHEN** the panel shows a rival named Ravenshore with 52 residents in the Medieval age and $1,234
- **THEN** its row reads "Ravenshore", "52", "Medieval" and "$1,234"

#### Scenario: Hidden without rivals

- **WHEN** a single-island world is shown
- **THEN** the HUD has no standings button

### Requirement: Rival islands and buildings in the UI

A `foreignIsland` rejection SHALL read "<rival name>'s island — you can't build here." The inspector on a rival building SHALL show the rival's name and colour, use the rival culture's tier names and hide Demolish. When the camera's island belongs to a rival, the island overlay SHALL show "<rival name> (rival)" and hide the stocks row. A `rivalAgeAdvanced` event SHALL show the banner "<rival name> enters the <age>".

#### Scenario: Foreign island text

- **WHEN** a placement on Ravenshore's island is rejected
- **THEN** the banner reads "Ravenshore's island — you can't build here."

#### Scenario: Rival inspector

- **WHEN** the player inspects a peasants' house of a Mediterranean rival
- **THEN** the inspector shows the rival's name, the tier name "Plebeians", and no Demolish button

#### Scenario: Rival island overlay

- **WHEN** the camera centers on Ravenshore's island
- **THEN** the island overlay reads "Ravenshore (rival)" and shows no stocks row

#### Scenario: Rival age banner

- **WHEN** a tick emits `rivalAgeAdvanced` for Ravenshore and the Renaissance
- **THEN** the session shows the banner "Ravenshore enters the Renaissance"

### Requirement: Rival market in the inspector

The inspector on a rival port SHALL show a Market section with "Sells" rows reading "<good> — $<sell price> — <quantity> available" and "Buys" rows reading "<good> — $<buy price> — wants <quantity>". An empty list SHALL read "Nothing for sale" or "Buying nothing".

#### Scenario: Market rows

- **WHEN** the player inspects a rival port whose island holds 42 wood and no tools
- **THEN** the Sells list has the row "Wood — $5 — 12 available" and the Buys list has the row "Tools — $22 — wants 20"

### Requirement: Buy and Sell in the manifest editor

For a rival port, the manifest editor SHALL label load actions "Buy" and unload actions "Sell", and each good row SHALL show the current price and offer quantity, or "no offer" when the rival has none for that good. Rival ports SHALL be selectable during route authoring like player ports.

#### Scenario: Buy label and price

- **WHEN** the player edits the manifest of a rival port that sells 12 wood
- **THEN** the load action reads "Buy" and the wood row shows "$5" and "12"

#### Scenario: Tapping a rival port

- **WHEN** the player taps a rival port while authoring a route
- **THEN** the port is appended to the in-progress waypoints

### Requirement: Routes button and route list

The HUD SHALL show a Routes button when the player owns a port or a ship, or the world has a route. It SHALL open a route list with one row per route in ID order. A row's title SHALL read "Route <n>" by list position, its stops line SHALL join the route's port stops with " → " (a player port reads "Your port (<x>, <y>)" from its anchor, a rival port "<rival name>'s port"), and its status SHALL read "Active", "Paused" or "Broken" followed by " · <n> ship" or " · <n> ships". Each row SHALL offer Pause or Resume, Assign ship and Delete, and tapping a row SHALL select it for the map overlay (tapping the selected row clears the selection). The list SHALL offer New Route.

#### Scenario: Routes button needs a port, ship or route

- **WHEN** the player owns a port
- **THEN** the Routes button is shown
- **WHEN** the player owns no port and no ship and the world has no route
- **THEN** the Routes button is hidden

#### Scenario: Route list row text

- **WHEN** the world has one active route from the player's port anchored at (3, 4) to rival Mosshold's port, with one ship assigned
- **THEN** the row reads "Route 1", "Your port (3, 4) → Mosshold's port" and "Active · 1 ship"

#### Scenario: Pausing from the route list

- **WHEN** the player taps Pause on an active route's row
- **THEN** a `setRoutePaused(id:paused: true)` command is enqueued

### Requirement: Assigning a ship to a route

The route list SHALL show the number of the player's idle ships (state `.idle`, no route). Assign ship on a row SHALL enqueue `assignShipToRoute` for the lowest-ID idle player ship. With no idle ship the button SHALL be disabled and read "No idle ship".

#### Scenario: Assign the first idle ship

- **WHEN** the player has idle ships 40 and 41 and taps Assign ship on route `R`
- **THEN** `assignShipToRoute(shipID: 40, routeID: R)` is enqueued

#### Scenario: No idle ship to assign

- **WHEN** the player's only ship is sailing a route
- **THEN** the idle ship count is 0 and Assign ship is disabled

### Requirement: Route mode

The player SHALL enter route mode from New Route in the route list, or from Route from here on any port's inspector, which adds that port as the first stop. Entering SHALL clear a pending placement, the tile menu and the route selection and SHALL reset the tool to inspect. While route mode is on, a world tap SHALL go to the route-authoring view-model (ports of any owner and water tiles add stops, land is rejected) and SHALL NOT select a tile or enqueue a command, a long-press SHALL do nothing, and the build palette and inspector SHALL be hidden. A bottom overlay SHALL list the stops and offer Undo (remove the last stop), Cancel and Commit. Its message SHALL read "Tap ports and water to add stops.", "Ships can't stop on land." after a rejected land tap, "A route needs at least two ports." after a commit with fewer than two ports, and "A red leg crosses land. Add water stops around it." after a commit with a red segment. A successful commit SHALL enqueue `CreateRoute` and leave route mode; a rejected commit SHALL stay in route mode.

#### Scenario: World taps add stops in route mode

- **WHEN** route mode is on and the player taps a water tile
- **THEN** the in-progress route gains a sea waypoint, the selected tile is unchanged and no command is enqueued

#### Scenario: Route from here starts at the port

- **WHEN** the player inspects a rival port and taps Route from here
- **THEN** route mode is on and its first stop is that port

#### Scenario: Long-press does nothing in route mode

- **WHEN** route mode is on and the player long-presses a tile
- **THEN** no tile menu is requested

#### Scenario: The overlay's buttons are not broken

- **WHEN** Undo, Cancel and Commit do not fit on one line, as in German on a narrow phone
- **THEN** Undo takes a line of its own and no label breaks inside a word

#### Scenario: Commit message for a lone port

- **WHEN** the player commits a route with one port stop
- **THEN** the overlay reads "A route needs at least two ports." and route mode stays on

#### Scenario: Land tap message

- **WHEN** the player taps a land tile in route mode
- **THEN** the overlay reads "Ships can't stop on land." until the next accepted tap

#### Scenario: Undo removes the last stop

- **WHEN** the player has stops port A, sea, port B with a manifest for B and taps Undo
- **THEN** the stops are port A and sea, and B's manifest is gone

#### Scenario: Commit leaves route mode

- **WHEN** the player commits a route between two ports over open water
- **THEN** a `CreateRoute` command is enqueued and route mode is off

### Requirement: Manifest editor sheet

Each port stop in the route-mode overlay SHALL open a manifest editor for that port. The editor SHALL list the port's actions in order and SHALL add an action from a verb, a good and a quantity from 5 to 100 in steps of 5 (default 20), and remove any action. At a player port an action SHALL read "Load <qty> <good>" or "Unload <qty> <good>"; at a rival port "Buy <qty> <good> — $<sell price>" or "Sell <qty> <good> — $<buy price>". At a rival port each good choice SHALL read "<good> — $<price> — <offer>" or "<good> — no offer". While the player holds an accepted order from that port's town, the sale choice of its good SHALL read "<good> — ordered: <units still due> by <season year>" instead and lead the sale choices, and the editor SHALL open on selling it. Done SHALL store the actions as the port's manifest (an empty list clears it); Cancel SHALL discard the edits.

#### Scenario: Draft adds and removes actions

- **WHEN** the player adds "load 20 planks" and "unload 10 wood" and removes the first
- **THEN** the draft holds only `unloadUpTo(wood, 10)`

#### Scenario: An ordered good leads the sale

- **WHEN** the player edits the manifest of a port whose town has an accepted order with 39 planks still due by Spring 1203
- **THEN** the editor opens on Sell with planks first, reading "Planks — ordered: 39 by Spring 1203"

#### Scenario: Rival port actions read buy and sell

- **WHEN** the player edits the manifest of a rival port that sells 12 wood, holding "load up to 20 wood"
- **THEN** the action reads "Buy 20 Wood — $5" and the wood choice for Buy reads "Wood — $5 — 12"

#### Scenario: Saved manifest rides on the route

- **WHEN** the player saves "unload 10 planks" for port B and commits a route from port A to port B
- **THEN** the `CreateRoute` command's manifest for B is `[unloadUpTo(planks, 10)]`

### Requirement: Top bar on iPad and Mac

On an iPad and on a Mac the menu buttons MUST keep their natural width, with their labels on one line. The status pill SHALL stay centred while there is room, then move toward the leading edge. On an iPad the menus SHALL then fold into More so that the pill stays whole, and only then SHALL the pill shrink. On a Mac the pill SHALL shrink first, down to room for most island names whole, and the menus SHALL fold into More only where that pill does not fit beside them; the name is left out only where it does not fit beside More. On both, the row shows as many as fit, in their usual order (the ferry after orders and goals), More lists the rest, and while a folded orders entry has an offer waiting, More carries the offer mark and says to VoiceOver that an offer waits. A folded entry's keyboard shortcut SHALL keep working. On an iPad the date gives up its words for its symbol, then the island name shortens, then the population's caption gives way to a symbol; on a Mac the pill closes up, the date keeps its words, the population's caption gives way, then the island name shortens. Money and the population figure are never shortened, and the date's words are shown whole or not at all. A name with no room to be read SHALL be left out whole, keeping the control that opens the stocks tray. Where even the smallest pill does not fit beside the menus (on an iPad, beside More), the menus SHALL take a second row. Nothing in the bar may leave the screen.

#### Scenario: More keeps its face when the bar is short of room
- **WHEN** More is offered less room than it needs, as in an iPad window 514 points wide
- **THEN** it keeps its size and its round background

#### Scenario: The orders entry stays on one line
- **WHEN** an iPad 744, 834 or 1210 points wide shows the orders entry, in German or English, with $999,800 and a long island name
- **THEN** the top bar is one row high and no wider than the screen

#### Scenario: The Mac orders entry stays on one line
- **WHEN** a Mac window 900, 1200 or 1440 points wide shows the orders entry, in German or English, with $999,800 and a long island name
- **THEN** the top bar is one row high and no wider than the window

#### Scenario: A narrow Mac window keeps the whole date
- **WHEN** a Mac window 900, 1200 or 1440 points wide shows $1,000,287 and the orders entry, in German or English
- **THEN** the date's words show whole, and the island name shortens if anything must

#### Scenario: A narrow Mac window folds menus into More
- **WHEN** a Mac window 900 points wide shows the ferry, the orders entry and goals, in German or English
- **THEN** the top bar is one row high, the island name shows, orders and the ferry keep their buttons, and More lists what does not fit

#### Scenario: A narrow Mac window shows a long name whole
- **WHEN** a Mac window 900 or 1000 points wide shows the orders entry on "Schafgarbenmoor", with $1,000 or $999,800, in German or English
- **THEN** the whole name shows, orders, goals and the ferry keep their buttons, and More lists what does not fit

#### Scenario: A wider Mac window folds nothing
- **WHEN** a Mac window 1200 or 1440 points wide shows every menu button it can have
- **THEN** every menu has its own button and the pill gives way instead

#### Scenario: A folded minimap entry keeps its key
- **WHEN** the minimap's entry is in More and the player presses M
- **THEN** the minimap shows or hides

#### Scenario: An iPad in portrait keeps season and year
- **WHEN** an iPad 744 or 834 points wide shows the date, money, population and the island name, in German or English
- **THEN** the pill shows all of them whole in one row, and More lists the menus that do not fit

#### Scenario: Only as many menus fold as the width demands
- **WHEN** an iPad in landscape has room for every menu beside the whole pill
- **THEN** every menu has its own button and there is no More

#### Scenario: A full pill keeps the population figure
- **WHEN** an iPad mini in portrait has no room for the population's caption
- **THEN** a symbol stands in for it and the figure shows whole at full size

### Requirement: Status pill and stocks tray

The status pill SHALL show the date, money, population, the current island's name and the speed control. Tapping the island name SHALL open the island's stocks tray under the pill, and tapping it again SHALL close it. The tray MUST be closed when a session starts, and MUST stay empty on a rival's island.

The HUD MUST NOT grow wider than the screen. Where the menus fold into More, More SHALL stay fully visible: the status pill gives way, the island name first, and money is never shortened. While the First steps capsule shows, the tray SHALL drop columns to fit beside it, and the capsule SHALL shorten to fit while the tray is open. Opening the tray SHALL collapse an expanded First steps card, and expanding the card SHALL close the tray.

#### Scenario: Six-digit money leaves More on screen
- **WHEN** the treasury holds $999,085 on a phone 375 points wide
- **THEN** the status pill and More both fit on the screen

#### Scenario: Tray beside the capsule
- **WHEN** the player opens the tray on a phone while the First steps capsule shows
- **THEN** the tray takes two columns and nothing leaves the screen

#### Scenario: Island name toggles the stocks tray
- **WHEN** the camera is on an island holding 12 wood and the player taps the island name
- **THEN** the stocks tray lists wood 12
- **WHEN** the player taps the island name again
- **THEN** the stocks tray is empty

### Requirement: Game speed

The speed control SHALL offer 1×, 2× and 3× game speed next to the pause button. At speed n each firing of the session's 10 Hz timer MUST advance the world by n ticks, then take one world snapshot, after the last of them, and hand the HUD and the audio layer that snapshot and all n ticks' events. On the compact idiom a single button SHALL step through 1×, 2× and 3× and back to 1×. Choosing a speed, or stepping it, SHALL also resume a paused game. Speed is session state and MUST NOT be saved.

#### Scenario: Double speed runs two ticks per timer firing
- **WHEN** the speed is 2× and the session's timer fires once
- **THEN** the world's tick count rises by 2

#### Scenario: Triple speed takes one snapshot a firing
- **WHEN** the speed is 3× and the session's timer fires once
- **THEN** one snapshot of the third tick reaches the audio layer, followed by the three ticks' events

#### Scenario: Compact speed button cycles
- **WHEN** the compact speed button is tapped three times starting from 1×
- **THEN** the speed reads 2×, then 3×, then 1×

#### Scenario: Choosing a speed resumes
- **WHEN** the game is paused and the player chooses 3×
- **THEN** the speed is 3× and the game is no longer paused

### Requirement: Performance reading

On iOS, Settings SHALL offer a "Show performance" switch, off by default. While it is on, the HUD SHALL show the average and longest time between frames and the number of frames over 34 ms, all over the last 10 seconds, and the last tick's time. The reading MUST take no touches. It MUST NOT cut a number off: in a narrow column its lines wrap.

#### Scenario: The reading covers the last ten seconds
- **WHEN** a 500 ms frame was drawn more than 10 seconds ago and every frame since took 10 ms
- **THEN** the longest frame reads 10 ms and no frame counts as over 34 ms

#### Scenario: A narrow column wraps the reading
- **WHEN** the reading stands beside an open First steps card on an iPhone SE
- **THEN** its lines wrap and no number is cut off

### Requirement: Test town

In Debug and TestFlight builds on iOS, the performance tab of the title screen's Settings SHALL offer "Open test town", with a note that it opens a big town for a speed test and that nothing in it is saved. When the App Store can't say which kind of build this is, the button MUST stay hidden. It SHALL open a bundled archipelago town with at least 100 player buildings, rival towns and four years played, read through the same migration and integrity checks as a save. It SHALL open with the camera on the densest built part of the town, at a zoom that fills an iPhone screen with buildings, and without the First steps guide. The town MUST NOT be written to a save, campaign progress or cloud storage, and its pause menu MUST NOT offer Save Game. The bundled town SHALL be under 1 MB and written by a checked-in generator (`make test-town`) that writes the same file from the same code.

#### Scenario: The test town is offered in Debug and TestFlight builds only
- **WHEN** a release build's App Store environment is production, or can't be read
- **THEN** no test town is offered, and it is offered in the sandbox environment

#### Scenario: The test town is a big archipelago town
- **WHEN** the bundled town is loaded
- **THEN** it is an archipelago sandbox with at least 100 player buildings, rival towns and four years played, and the file is under 1 MB

#### Scenario: The test town opens on its buildings
- **WHEN** the test town is opened on an iPhone 17 or an iPhone SE
- **THEN** at least half of the player's buildings are in view, clear of the top row and the build controls, and no First steps guide shows

#### Scenario: Opening, playing and leaving the test town writes nothing
- **WHEN** a player with two saved towns opens the test town, plays past a season change, sends the app to the background and quits to the title
- **THEN** no save file is written or removed, and Continue and Your Towns are as they were

### Requirement: A closed game stops ticking

A session's tick timer SHALL stop when the game closes: when the player returns to the title, when another town replaces it, or when a game left from before ends. A closed session's world MUST NOT advance from the timer, even while something still refers to it. The timer MUST NOT keep a session alive, and SHALL stop itself when its session is released without closing. Pausing and moving to the background do not close a game.

#### Scenario: A closed game's timer no longer fires
- **WHEN** a session is ended and something still refers to it
- **THEN** its timer is stopped and its world's tick count no longer rises

#### Scenario: A replaced game is released and its timer stops
- **WHEN** the player opens another town, then returns to the title
- **THEN** each dropped session is released and its timer is stopped, while the town on screen keeps ticking

#### Scenario: A game dropped without closing stops its timer
- **WHEN** a session is released without being ended
- **THEN** its timer stops at its next firing

### Requirement: A town out of sight stands still

On iPhone, iPad and Apple TV, the town SHALL stop when the app goes to the background and SHALL go on at the speed the player chose when the app comes back. Only the background counts, not an inactive app (Control Center, a call banner, the app switcher). With several windows, the town stops only when none is on screen. This stop is not the player's pause: the HUD shows no pause, the save records none, and a town that the player paused, or that waits for a notice, stays as it was. The app MUST NOT make up ticks for the time away. The autosave on leaving holds the town as it was when the app left. On the Mac, the town keeps running.

#### Scenario: Leaving the app and coming back
- **WHEN** a town at the fastest speed goes to the background and the app comes back
- **THEN** no tick ran while it was away, and it goes on at the fastest speed

#### Scenario: A town the player paused stays paused
- **WHEN** a paused town goes to the background and the app comes back
- **THEN** it is still paused

#### Scenario: Turning inactive does not stop the town
- **WHEN** the app turns inactive without going to the background
- **THEN** the town keeps running

### Requirement: Build categories, rail and drawers

The build controls SHALL offer three categories, Town, Gather and Craft, followed by Road and Demolish. Every player-buildable kind except the road MUST belong to exactly one category. Tapping a category SHALL open its drawer, which lists the category's visible kinds with their sprite, name, cost and lock state; tapping the open category again SHALL close it. Picking a kind in the drawer SHALL arm that tool and close the drawer. A locked kind MUST be shown dimmed with a lock and MUST NOT arm. Arming any build or demolish tool SHALL clear the selection. Opening a sheet SHALL close the drawer. With no drawer open, the category of the armed kind SHALL be highlighted. On the Mac the keys 1, 2 and 3 SHALL open the Town, Gather and Craft drawers, R SHALL arm the road and X SHALL arm demolish.

#### Scenario: Kinds sort into categories
- **WHEN** the category of the house, the lumberjack hut, the sawmill and the road is queried
- **THEN** they are Town, Gather, Craft and none

#### Scenario: Every buildable kind has one category
- **WHEN** the categories of every palette kind other than the road are queried
- **THEN** each kind has a category, and the three drawers together list each kind once

#### Scenario: Picking a drawer tile arms and closes
- **WHEN** the player opens the Craft drawer and picks the sawmill
- **THEN** the sawmill tool is armed, no drawer is open, and Craft is highlighted

#### Scenario: Locked drawer tile does nothing
- **WHEN** the player opens the Gather drawer and picks the mine before Mining is researched
- **THEN** no tool is armed and the Gather drawer stays open

#### Scenario: Arming clears the selection
- **WHEN** a building is selected and the player arms the road
- **THEN** nothing is selected

#### Scenario: Rail hotkeys
- **WHEN** the rail's hotkeys are queried
- **THEN** Town is 1, Gather is 2, Craft is 3, Road is R and Demolish is X

### Requirement: Tool strip

While a build or demolish tool is armed, the HUD SHALL show a tool strip with the tool's name, its cost, a one-line hint naming the building, the material chips for the island under the camera when no tile is hovered, and a cancel button that returns to inspect. The undo button of the last placement SHALL sit directly above the tool strip on every device and in every orientation, and the placement rejection banner and the other banners above it. On an iPhone the placement bar takes the strip's place while a building waits for confirmation. The hint SHALL read "Tap or drag to place <building>" on touch devices and "Click or drag to place <building>" on the Mac, with the building's name in lower case, and for demolish "Tap a building to demolish" or "Click a building to demolish".

#### Scenario: Tool strip chips without hover
- **WHEN** the sawmill tool is armed, no tile is hovered, and the camera is on the starting island
- **THEN** the armed cost breakdown lists 4 wood with 6 on hand and 1 plank with 5 on hand

The strip MUST show the name and the price whole. The material chips stand beside them in one row where they fit; where they do not, they take a row of their own under the name and the hint, inside the same strip. Whether they fit SHALL be judged as if each stock had six digits, so that a stock changing while the tool stays armed neither adds nor removes a row. The strip SHALL stand in the middle of its row, beside the minimap where it shows, and SHALL neither move nor change rows when the undo button appears or goes. The button's text SHALL take the longest form that fits the row.

#### Scenario: Two materials on a small iPhone
- **WHEN** the granary is armed on a 375-point iPhone in portrait, in German or English
- **THEN** the name and the price show whole, and the wood and plank chips sit on a second row

#### Scenario: One material that fits
- **WHEN** the house is armed on the same phone
- **THEN** its plank chip sits beside the name in one row

#### Scenario: A stock gains a digit
- **WHEN** a stock goes from 999 to 1000 while a building is armed
- **THEN** the strip keeps its height

#### Scenario: Undo appears above the strip
- **WHEN** the player places an armed building on an iPhone or iPad
- **THEN** the undo button shows directly above the strip, and the strip keeps its place, width and height

#### Scenario: A banner while the undo button shows
- **WHEN** a placement is rejected or a banner shows while the undo button does
- **THEN** the banner stands above the button, which stays directly above the strip

#### Scenario: One material on a small iPhone held sideways
- **WHEN** a building that takes one material is armed on a 667-point iPhone in landscape, with the minimap hidden, its default there
- **THEN** its chip sits beside the name in one row

#### Scenario: Tool strip hint
- **WHEN** the tool strip hint is built for the house on a touch device and for demolish on the Mac
- **THEN** it reads "Tap or drag to place house" and "Click a building to demolish"

### Requirement: Quit asks whether to save

On the Mac, the pause menu's Quit SHALL ask whether to save first, offering Save and Quit, Quit Without Saving and Cancel. Save and Quit SHALL save and then quit; if the save fails the game MUST stay open and say in plain words that it couldn't save and whether the town has an earlier save. Quit Without Saving SHALL quit without saving. Cancel SHALL leave the game paused.

#### Scenario: Quit asks before terminating
- **WHEN** the player chooses Quit in the pause menu
- **THEN** the save-or-discard prompt shows and nothing is saved or quit yet

#### Scenario: Save and quit saves then terminates
- **WHEN** the player chooses Save and Quit
- **THEN** the game saves and then quits

#### Scenario: Quit without saving skips the save
- **WHEN** the player chooses Quit Without Saving
- **THEN** the game quits without saving

#### Scenario: A failed save keeps the game open
- **WHEN** the player chooses Save and Quit and the save fails
- **THEN** the game does not quit and the pause menu reports "Couldn't save"

### Requirement: Forestry in the inspector and while placing

The inspector's key lines for a lumberjack hut SHALL include "Trees in reach: N" after its "Road:" line, and for a forester "Open grass in reach: N", with N taken from the snapshot. While a lumberjack hut or a forester is armed for placement and has a candidate anchor, the tool strip hint SHALL end with the count that site would reach: " · 9 trees in reach" for a hut and " · 12 open grass in reach" for a forester.

#### Scenario: Hut key lines show trees in reach
- **WHEN** the player selects a lumberjack hut whose snapshot count is 7
- **THEN** its key lines start with "State:", "Road:" and "Trees in reach: 7"

#### Scenario: Forester key lines show open grass
- **WHEN** the player selects a forester whose snapshot count is 12
- **THEN** its key lines include "Open grass in reach: 12"

#### Scenario: Tool strip hint shows trees at the candidate site
- **WHEN** a lumberjack hut is armed on a touch device and its candidate anchor would reach 9 trees
- **THEN** the tool strip hint reads "Tap or drag to place lumberjack · 9 trees in reach"

#### Scenario: Tool strip hint without a candidate site
- **WHEN** a forester is armed on the Mac and has no candidate anchor yet
- **THEN** the tool strip hint has no count

### Requirement: Game-over banner and tools

While the game is over, the game screen SHALL show a banner titled "Bankrupt" that says the treasury stayed in the red too long and that the player can still save from the pause menu, or quit to the title to load a save or start a new game. The banner MUST NOT expire and MUST take the place of any other banner. It SHALL also show when a lost game is loaded. While the game is over, the session MUST NOT queue any player command. The build rail and its drawers SHALL be disabled, only the inspect tool SHALL arm, taps and drags MUST NOT place or demolish, a long-press SHALL NOT open the tile menu, and a tile menu choice SHALL do nothing. The research button SHALL be disabled. The inspector's Demolish, commission, export and Route-from-here controls and the route list's New Route and per-route actions SHALL be disabled, and route mode SHALL NOT start. When the game ends, any armed tool, pending placement, tile menu request and route mode SHALL be cleared.

#### Scenario: Bankruptcy banner stays up

- **WHEN** the game is over and 100 more ticks pass
- **THEN** the session's banner is titled "Bankrupt" and names the pause menu and the title screen

#### Scenario: Build tools stay off after game over

- **WHEN** the game is over and the player arms the road, then taps a free tile
- **THEN** the inspect tool stays armed and no command is queued

#### Scenario: Game over disarms the armed tool

- **WHEN** the sawmill tool is armed and a tick emits `gameOver`
- **THEN** the inspect tool is armed and no placement is pending

#### Scenario: Research is off after game over

- **WHEN** the game is over and the player chooses an available tech
- **THEN** research is reported unavailable and no command is queued

#### Scenario: Tile menu stays shut after game over

- **WHEN** the game is over, a building is selected, and the player picks Road from a tile menu
- **THEN** the session offers no tile menu, the inspect tool stays armed and no command is queued

#### Scenario: Inspector and route actions are off after game over

- **WHEN** the game is over and the player demolishes the selected building, commissions art, picks an export, starts a route or pauses a route
- **THEN** no command is queued and route mode does not start

#### Scenario: Game over ends route mode

- **WHEN** route mode is open and a tick emits `gameOver`
- **THEN** route mode ends

### Requirement: Town center market panel

Selecting a player town center SHALL show a market section in the inspector's details. It SHALL list, in catalog order, every good the market sells (a non-zero buy limit) and every good with a non-zero limit that the island holds or produces or that the player traded this season, as "Wood — buy $6 (10 left) · sell $2 (20 left)", leaving out a side whose limit is 0. The other goods with a non-zero limit SHALL be collapsed under an "Other goods (N)" button, which shows them, in catalog order, when chosen. Each row SHALL offer Buy 1, Buy 5, Sell 1 and Sell 5, each enqueueing the matching market command for that town center. A Buy button SHALL be disabled when nothing is left to buy, the town center is full, or the balance is below the price. A Sell button SHALL be disabled when nothing is left to sell or the island holds none of the good. Every button SHALL be disabled after the game is over. A rival's town center SHALL show no market.

#### Scenario: Town market rows
- **WHEN** the player selects their town center at the start of a season with $1,000
- **THEN** the market's first row reads "Wood — buy $6 (10 left) · sell $2 (20 left)" and the tools row, under Other goods, reads "Tools — sell $15 (20 left)"

#### Scenario: Goods the island cannot use are collapsed
- **WHEN** the player selects their town center in a new Northern European game
- **THEN** wood is among the visible rows, and Wine, Tea and Coffee are listed only under Other goods

#### Scenario: Goods the island holds are shown
- **WHEN** the island holds 3 tools
- **THEN** the tools row is among the visible rows

#### Scenario: Goods the island produces are shown
- **WHEN** an operational producer of tools on the player's island
- **THEN** tools are among the visible rows

#### Scenario: A good sold out this season stays visible
- **WHEN** the island holds no tools, produces none, and the player sold tools this season
- **THEN** tools stay among the visible rows instead of collapsing under Other goods

#### Scenario: Buy button enqueues a market command
- **WHEN** the player taps Buy 5 on the wood row of their town center
- **THEN** a `marketBuy` command for that town center, wood and 5 is enqueued

#### Scenario: Buy disabled at the limit
- **WHEN** the player has bought 10 wood this season
- **THEN** both wood Buy buttons are disabled

#### Scenario: Buy enabled while a warehouse has room
- **WHEN** the player's town center is full and a warehouse on its island has room
- **THEN** the wood Buy buttons are enabled

#### Scenario: Sell disabled without stock
- **WHEN** the player's island holds no iron
- **THEN** both iron Sell buttons are disabled

#### Scenario: Market locked after game over
- **WHEN** the game is over and the player selects their town center
- **THEN** every market button is disabled

#### Scenario: No market at a rival town center
- **WHEN** the player selects a rival's town center
- **THEN** the inspector shows no market section

### Requirement: Deficit hint

The first time in a session that the treasury is below zero, the game screen SHALL show the deficit hint as its banner: on the tick that emits `bankruptcyWarning`, or when the session starts with the treasury already below zero and the game not over. On the tick it shows, the hint SHALL take the place of any other banner that tick raises. Its title SHALL be "In the red: upkeep $<upkeep> vs tax $<tax>", with the upkeep and tax of one collection as they stand when it shows. Its description SHALL read "Residents pay tax only when fed. Build a farm, fill your houses, and sell surplus at the town center's market."

While the hint shows, the simulation SHALL be paused without opening the pause menu, so the bankruptcy grace does not run down. The hint SHALL stay until the player dismisses it, with its Resume button, with the pause control or, on the Mac, with Esc; dismissing it resumes the simulation. On Apple TV the Resume button SHALL take focus when the hint shows. The hint SHALL show at most once per session, and the game-over banner SHALL take its place once the game is over.

#### Scenario: Deficit hint names the cause

- **WHEN** a tick emits `bankruptcyWarning` while one collection's upkeep is $14 and its tax is $9
- **THEN** the session shows a banner titled "In the red: upkeep $14 vs tax $9" that names food, houses and the market

#### Scenario: Deficit hint pauses until dismissed

- **WHEN** the deficit hint shows and the session is stepped 100 times
- **THEN** the tick count does not change and the hint still shows, and after the player dismisses it the next step advances the tick

#### Scenario: Deficit hint wins its tick

- **WHEN** a tick emits `bankruptcyWarning` and a history event together
- **THEN** the session shows the deficit hint, not the history event

#### Scenario: Deficit hint on loading a save in the red

- **WHEN** a session starts on a world whose treasury is below zero and whose game is not over
- **THEN** the session shows the deficit hint and is paused
- **AND** the status bar behind it shows the town's money, residents and island

#### Scenario: Deficit hint shows once

- **WHEN** the player dismisses the hint and a later tick emits `bankruptcyWarning` again in the same session
- **THEN** no deficit hint shows

### Requirement: Count capsule over the ghost

While a lumberjack hut, forester or mine ghost stands where it could be placed, the HUD SHALL show a capsule centred just above the ghost's roof, moving with it: "N trees in reach" for a hut, "N open grass in reach" for a forester, and "Mine site: N rock tiles" for a mine, with N the mountain tiles under its plot. A hut's or forester's capsule SHALL be neutral glass at 5 or more, amber at 1 to 4, and red at 0; it warns and never blocks placement. Its type SHALL be 13 points on touch devices, 12 points on the Mac and 24 points on Apple TV. On iOS, while the placement HUD shows, the capsule SHALL stay a gap above the HUD's upper nudge arrows at any zoom. It SHALL keep clear of the arrows where they are drawn, also while quick taps hold them away from the ghost; it then waits at the top of the screen rather than going under them. The capsule SHALL stay whole on screen, clear of the top bar, the minimap and the bars at the bottom: it shifts rather than shrinks its text, and goes under the ghost and the HUD's buttons when there is no room above. The capsule SHALL NOT show for a ghost that could not be placed there, nor for a selected building, whose count the inspector shows.

#### Scenario: Nudging under held arrows
- **WHEN** the player nudges a ghost by quick taps and the arrows hold their place
- **THEN** the capsule follows the ghost without covering an arrow, and moves one way only until the arrows move to the ghost

#### Scenario: Enough trees reads neutral
- **WHEN** a lumberjack hut ghost could be placed where 18 trees are in reach
- **THEN** the capsule reads "18 trees in reach" in the neutral tone

#### Scenario: Few trees read amber
- **WHEN** the ghost's site has 3 trees in reach
- **THEN** the capsule reads "3 trees in reach" in the amber tone

#### Scenario: No trees read red
- **WHEN** the ghost's site has no trees in reach
- **THEN** the capsule reads "No trees in reach" in the red tone, and the ghost may still be placed

#### Scenario: Mine site count
- **WHEN** a mine ghost stands on a valid plot with 4 rock tiles
- **THEN** the capsule reads "Mine site: 4 rock tiles"

#### Scenario: The capsule clears the nudge arrows
- **WHEN** a hut is pending placement on an iPhone at zoom 0.5
- **THEN** the capsule's bottom lies above the top of the north-east and north-west arrows

#### Scenario: The capsule stays on screen with its building at an edge
- **WHEN** a forester is placed near the right edge of an iPhone SE
- **THEN** the capsule moves left until its whole text is on screen

#### Scenario: No room above the ghost
- **WHEN** the ghost stands just under the top bar
- **THEN** the capsule sits under the ghost and the HUD's buttons

#### Scenario: Apple TV type size
- **WHEN** the capsule shows on Apple TV
- **THEN** its text is 24 points

### Requirement: Interface actions make a sound

CityUI SHALL send each interface sound to `UISounds.sink`, which the app shell sets at launch:
- `tap`: choosing Continue, New Game or Settings on the title screen, and inspecting a tile;
- `select`: choosing a build tool;
- `toggle`: the player pausing or resuming, with the pause button, a pause hotkey or the Apple TV Menu button. A pause the game makes itself (a sheet, going to the background, Back or Escape opening the pause menu, a load) SHALL make no sound;
- `open`: opening a build drawer;
- `close`: closing a build drawer;
- `reject`: a placement the rules reject, when its message shows. The simulation never sees such a placement, so its `placementRejected` event cannot carry this sound.

With no sink set, nothing SHALL happen.

#### Scenario: Title menu choices tap
- **WHEN** the player chooses New Game, then Settings, on the title screen
- **THEN** the sink receives `tap` twice

#### Scenario: Build drawer opens and closes with a sound
- **WHEN** the player opens the Gather drawer and then closes it
- **THEN** the sink receives `open`, then `close`

#### Scenario: Tools and pause make a sound
- **WHEN** the player picks the road tool, then pauses
- **THEN** the sink receives `select`, then `toggle`

#### Scenario: A rejected placement knocks
- **WHEN** the player taps a water tile with the house tool armed
- **THEN** the sink receives `reject`

#### Scenario: A pause the game makes is silent
- **WHEN** the game sets its paused state itself, without the player's pause action
- **THEN** the sink receives nothing

### Requirement: Title screen shows the island

When the app has registered a world renderer, the title screen SHALL draw the starting island (single island, seed 0, with finished houses around the town center) behind its menu. The island SHALL be built off the main thread; until it is ready, and when no renderer is registered, the title screen SHALL show a plain warm gradient. The camera SHALL drift around the town center, never more than 4 tiles from it, and the light SHALL move forward as a time-lapse: from morning to evening (time-of-day fraction 0.30 to 0.82) over 150 seconds, then through the night back to morning over 10 seconds. The clock MUST NOT run backwards, so residents never walk in reverse. With Reduce Motion on, the camera SHALL stay on the town center and the time of day SHALL stay at 0.45. The backdrop MUST NOT take touches, clicks or focus.

#### Scenario: Title camera drifts around the town center
- **WHEN** the title backdrop has run for 0, 20 and 300 seconds
- **THEN** the camera centers differ from each other, and each is within 4 tiles of the town center

#### Scenario: Title light moves from morning to evening
- **WHEN** the title backdrop has run for 0, 145 and 160 seconds
- **THEN** the time-of-day fraction is 0.30, above 0.8, and 0.30 again, and the tick count grew at every step

#### Scenario: Title night passes quickly
- **WHEN** the title backdrop runs through one 160-second light cycle
- **THEN** the time of day is night for at most 10 seconds of it

#### Scenario: Title backdrop stands still under Reduce Motion
- **WHEN** Reduce Motion is on and the title backdrop has run for 0 and 300 seconds
- **THEN** both cameras are centered on the town center and the time-of-day fraction is 0.45

#### Scenario: Title backdrop without a renderer
- **WHEN** no world renderer is registered
- **THEN** the renderer registry has no factory, and the title backdrop draws only the gradient

### Requirement: Title menu entrance

When the title screen appears, the title and each menu button SHALL fade in and rise 16 points into place, one after another, the item at position n (the title is 0) starting n × 0.08 seconds after the screen appears. On Apple TV the items SHALL only rise, staying opaque, so the default focus can land on Continue (or New Game without a save) while they enter. With Reduce Motion on, every item SHALL appear at once in place.

#### Scenario: Menu items enter in order
- **WHEN** the title screen appears with Reduce Motion off
- **THEN** item 0 starts at 0 seconds, item 3 at 0.24 seconds, and an item that has not entered sits 16 points below its place

#### Scenario: Menu items appear at once under Reduce Motion
- **WHEN** the title screen appears with Reduce Motion on
- **THEN** every item starts at 0 seconds with no offset and no animation

### Requirement: Title menu buttons respond to touch and pointer

On iPhone, iPad and Mac a title menu button SHALL scale to 0.96 while pressed and to 1.03 while the pointer hovers over it. With Reduce Motion on it SHALL keep its size and darken while pressed instead. On Apple TV the title menu SHALL keep the system bordered button styles, so focus lifts and tilts the button natively.

#### Scenario: Pressed and hovered button scale
- **WHEN** a title menu button is pressed, hovered, or neither, with Reduce Motion off
- **THEN** its scale is 0.96, 1.03 and 1

#### Scenario: Pressed button under Reduce Motion
- **WHEN** a title menu button is pressed with Reduce Motion on
- **THEN** its scale is 1 and its brightness is lowered

### Requirement: First-hour guide

The game screen SHALL show a "First steps" guide while all of these hold: at least one step is open, the game is not over, the player has not hidden the guide this session, and the session has not seen every step met. It SHALL show in every game mode and difficulty, with no time limit. The guide SHALL list five steps in this order:

1. "Build a farm", met when the player owns an operational farm.
2. "Make planks: a lumberjack and a sawmill", met when the player owns an operational lumberjack hut and an operational sawmill.
3. "Build 3 houses on a road", met when the player owns at least 3 operational houses with a road beside them.
4. "Earn more tax than upkeep", met when one collection's tax, as `World.playerTaxAndUpkeep` reports it, is more than its upkeep.
5. "Sell surplus at the market", met when the player has sold at least one unit at a town center market this season.

A step SHALL count as met when the world meets it as it stands, so a loaded save shows the steps its world meets, and SHALL then stay met for the rest of the session. Buildings of other owners SHALL NOT count. Each step SHALL carry one line saying why it matters: farms feed residents, a house needs planks, residents pay tax, tax against upkeep decides the treasury, and the market turns surplus into cash; a line that names a gesture SHALL use the platform's verb: "Tap" on iPhone and iPad, "Click" on the Mac, "Select" on Apple TV.

The guide SHALL show the tax, the upkeep and the net (tax minus upkeep) of one collection as they stand, and SHALL mark the net as negative when it is below zero. The guide SHALL NOT pause the simulation or take input focus, and SHALL offer a control that hides it for the rest of the session. On a screen narrower than 600 points or shorter than 500 points the guide SHALL collapse to one line with the count of met steps and the net, which expands when activated; assistive technologies SHALL hear the collapsed line as the count and the net in words, and SHALL be able to expand and collapse it. The expanded guide SHALL stay on screen, scrolling where it is taller than the room under the top bar, and where the minimap sits in the bottom corner the minimap SHALL step aside until the guide collapses.

#### Scenario: Guide shows on a new game

- **WHEN** a session starts on a new game at tick 0
- **THEN** the guide shows with all five steps open and the simulation is not paused

#### Scenario: Farm step met by a farm

- **WHEN** a farm the player placed finishes construction
- **THEN** the "Build a farm" step is met

#### Scenario: Planks step needs both buildings

- **WHEN** the player owns an operational lumberjack hut and no sawmill
- **THEN** the "Make planks" step is still open

#### Scenario: Guide tracks the houses step

- **WHEN** the player owns 2 operational houses on a road and a third house on a road finishes construction
- **THEN** the "Build 3 houses on a road" step is met

#### Scenario: Houses off the road don't count

- **WHEN** the player places 3 houses with no road beside them and they finish construction
- **THEN** the "Build 3 houses on a road" step is still open

#### Scenario: Rival buildings don't count

- **WHEN** a rival owns an operational farm, lumberjack hut, sawmill and 3 houses on a road, and the player owns none
- **THEN** every step of the player's guide is open

#### Scenario: Tax step needs more tax than upkeep

- **WHEN** one collection's tax equals its upkeep
- **THEN** the "Earn more tax than upkeep" step is still open

#### Scenario: Guide shows the ledger

- **WHEN** one collection's tax is $12 and its upkeep is $36
- **THEN** the guide shows tax $12, upkeep $36 and a negative net of $24

#### Scenario: Market step met by a sale

- **WHEN** the player sells 5 planks at the town center market
- **THEN** the "Sell surplus at the market" step is met

#### Scenario: Market step stays met after the season

- **WHEN** the player sold at the market and a new season resets the market ledger
- **THEN** the "Sell surplus at the market" step is still met

#### Scenario: Hiding the guide

- **WHEN** the player hides the guide
- **THEN** the guide does not show again in that session

#### Scenario: Guide stays past year one

- **WHEN** the in-game date reaches the second year with a step still open
- **THEN** the guide still shows

#### Scenario: Guide leaves when every step is met

- **WHEN** the last open step is met
- **THEN** the guide does not show again in that session

#### Scenario: Loaded save shows its steps

- **WHEN** a session starts on a save whose player owns an operational farm, lumberjack hut and sawmill
- **THEN** the guide shows the farm and planks steps as met

#### Scenario: Guide collapses on short screens

- **WHEN** the game screen is 844 by 390 points
- **THEN** the guide shows as its one-line form

#### Scenario: Open guide scrolls on a short screen

- **WHEN** the player expands the guide on a screen too short to hold it
- **THEN** the guide ends at the bottom of the screen and every step can be scrolled into view

#### Scenario: Minimap steps aside for the open guide

- **WHEN** the minimap shows on an iPhone in landscape and the player expands the guide
- **THEN** the minimap is hidden until the guide collapses, and the tool strip does not move

### Requirement: Tool strip warns while the guide shows

While the first-hour guide shows, the tool strip caption SHALL add a warning to the armed building's hint: for a house while the player owns no operational farm, "No farm yet: residents need food"; for any building with upkeep, "Upkeep <amount> per collection", the difficulty-scaled upkeep of one collection the building would pay at its candidate site, with any culture upkeep relief there, written as the HUD writes money. When the guide does not show, or neither case applies, the caption SHALL be the same as without this requirement.

#### Scenario: Caption warns about food

- **WHEN** the guide shows, the player owns no operational farm and arms the house
- **THEN** the tool strip caption ends with "No farm yet: residents need food"

#### Scenario: Caption names upkeep

- **WHEN** the guide shows on Hard and the player arms the sawmill
- **THEN** the tool strip caption ends with the sawmill's Hard upkeep per collection

#### Scenario: Caption unchanged without the guide

- **WHEN** the player has hidden the guide and arms the house with no farm
- **THEN** the tool strip caption is the same as without this requirement

### Requirement: Pinch-to-zoom hint
On a touch device, the first game screen of a new game SHALL show a banner titled "Pinch to zoom" once per install, through the session banner. A session counts as a new game when the title screen committed it from the New Game dialog; a loaded save SHALL NOT show the hint. The device remembers the hint only once the banner has shown.

#### Scenario: Pinch hint is offered once
- **WHEN** the hint is asked for twice on the same device
- **THEN** the first time shows it and the second does not

#### Scenario: A new game's session offers the pinch hint, a continued one does not
- **WHEN** the title screen commits a world from the New Game dialog, and then one from Continue
- **THEN** the first session offers the hint and the second does not

#### Scenario: A loaded save skips the pinch hint
- **WHEN** a session that did not come from a new game asks for the hint, even at tick zero
- **THEN** no banner shows and the hint stays available for the next new game

#### Scenario: Pinch hint shows as a banner that expires
- **WHEN** the pinch hint shows and the banner's ticks pass
- **THEN** the banner is gone

### Requirement: HUD chrome caps Dynamic Type
The HUD's chrome (the status pill, the More and menu buttons, the First steps capsule, the coachmark, the build bar and its drawer tiles, the tool strip, the session banner and the date chip) SHALL stop growing at the `accessibility1` text size. Icon buttons SHALL NOT scale with the text. One-line labels SHALL shrink and then truncate rather than wrap, and a word MUST NOT break across lines. Sheets and panels SHALL keep scaling with the text.

#### Scenario: Chrome stays on screen at the largest text
- **WHEN** the text size is accessibility 5 on an iPhone in portrait
- **THEN** the More button, the First steps capsule and the coachmark keep their `accessibility1` size, and no word in them breaks

### Requirement: Building-problem hint
When a building of the player's has shown a status icon with the same problem for 100 ticks, the session SHALL show a banner titled "<Building> has a problem" with the problem text and "Tap it for details.", once no other banner shows. Each distinct problem text SHALL be named once per session.

#### Scenario: A standing problem names the building
- **WHEN** a farm with no road has stood for 100 ticks
- **THEN** the banner reads "Farm has a problem" with "No road: connect it to a road. Tap it for details."

#### Scenario: A problem that clears is not named
- **WHEN** the farm gets its road before 100 ticks pass
- **THEN** no problem banner shows

#### Scenario: The problem banner skips a rival's building
- **WHEN** a rival's building has a status icon for 100 ticks
- **THEN** no problem banner shows

#### Scenario: Each problem is named once
- **WHEN** the banner has shown and expired
- **THEN** the same problem does not raise it again

### Requirement: Touch placement hint
On a phone or an iPad, the tool strip's hint for a building other than a road SHALL read "Tap to position, then tap ✓ to place". A road's hint SHALL read "Tap or drag to place road". The Mac and Apple TV hints do not change.

#### Scenario: A road hint keeps tap or drag on touch
- **WHEN** the road tool is armed on a phone
- **THEN** the hint reads "Tap or drag to place road"

### Requirement: Road callout keeps off neighbours
When the callout of a selected road would cover a building within three tiles, it SHALL move to the opposite side or to a side of the road that covers none; when no side is clear it SHALL keep its usual side. On a phone the callout is 264 points wide.

#### Scenario: Callout keeps off a neighbouring building
- **WHEN** the road's usual callout side covers a farm and the opposite side is clear
- **THEN** the callout takes the opposite side

#### Scenario: A road's neighbours are the buildings beside it, not the road network
- **WHEN** a road in a run of roads is selected beside a farm
- **THEN** the buildings the callout avoids are the farm alone, and no road

#### Scenario: Other selections have no neighbours to avoid
- **WHEN** a farm is selected
- **THEN** the callout avoids nothing

#### Scenario: Callout keeps its usual side when no side is clear
- **WHEN** every side of the road would cover a building
- **THEN** the callout keeps its usual side

### Requirement: Phone date chip
A phone SHALL show the date in a 26-point chip with a season glyph under the status pill, at the left edge. The chip SHALL give way first: it is hidden at the `accessibility1` text size and above, and on a screen too narrow to hold it beside the First steps capsule.

#### Scenario: The date chip yields when the row is tight
- **WHEN** the text size is accessibility 1 or larger, or the width cannot hold the chip beside the capsule
- **THEN** the chip is hidden

#### Scenario: The date chip shows a glyph for the season
- **WHEN** the season is autumn
- **THEN** the chip's glyph is a leaf, and each of the four seasons has its own

### Requirement: Landscape drawer clears the status pill
On a screen shorter than 500 points, an open build drawer SHALL start below the top bar and its tiles SHALL scroll in the height that is left, at least 96 points.

#### Scenario: A drawer on a short screen leaves room for the status pill
- **WHEN** the drawer opens on a 402-point-tall screen
- **THEN** its tile area is shorter than the usual 280 points

### Requirement: A new game ends the old one first

When the title screen commits a new game while one is running, it SHALL end the old game session before creating the new one, so the old game's end handlers run before the new game's sounds start.

#### Scenario: A new game ends the old one before it starts
- **WHEN** a game is committed while another is running
- **THEN** the old session's end handler runs before the session factory creates the new session

### Requirement: Inspector callout width

The inspector callout SHALL be 220 points wide on iPhone, iPad and Mac, and 520 points wide on Apple TV, so its lines stay readable from across the room.

#### Scenario: Inspector callout width per idiom
- **WHEN** the HUD idiom is phone, pad, mac or tv
- **THEN** the callout is 220, 220, 220 and 520 points wide

### Requirement: Inspector callout beside the building

Selecting a building SHALL show the inspector as a callout next to it: 14 points right of the building's edge when the build controls are in the rail, 12 points below it when they are in the dock. When that side has no room the callout MUST flip to the other side, and it MUST stay inside the area the status pill, menus, rail and dock leave free; only an open callout that a banner along the bottom moves up MAY reach past that area's top. A callout that opens MUST also stay clear of the open stocks tray and a session banner wherever a part of that area below, above or beside them holds it; where none does, as with tray and banner together on a short landscape phone, they draw over it. In a free area under 260 points tall the header scrolls with the details, so the footer stays on screen. While the callout stays open on the same building, with the same camera, screen size and Details state, lines that come and go, such as a warning, and a session banner that comes and goes, MUST NOT move its buttons, except as below. The card grows and shrinks above its footer, and its scrolling list gives way but keeps about one row, 44 points; where neither the room above the card nor its list can give enough for a warning, the buttons move by what is missing. A session banner from the top draws over the card, which stays and shortens its list, unless it reaches the footer: then the card MUST clear it. A list with buttons (a town center's market, a port that brings goods home, or a commission, export or Route-from-here control) MUST NOT shorten for it, so its rows stay where they are and the banner takes the taps; on Apple TV, and once the game is over, it shortens like any other. A session banner along the bottom that reaches the footer moves the card up by the overlap; where the footer is in two rows, it moves by at least the footer's height and half a 44 point touch area, so that Demolish takes no tap where another button was. When the banner goes, the buttons MUST be where they were. A house's or producer's callout that shows no warning yet SHALL open at least 90 points under the free area's top where it still fits there, so it has that room to grow. This room MUST NOT move a callout that stands above its building down from its place; where that leaves less room than a warning needs, the buttons move by what is missing. The callout SHALL show the building's name with a house's tier beside it, a residents meter for a house, and its key lines: residents for a house, its needs shown as chips instead of a line (see "Callout shows goods as icons"), then, below its top tier, "Next: <tier> need <goods>" naming the goods the next tier needs that its own tier does not, otherwise state and road, followed by a "Problem:" line naming the building's issue when it has one, shown with a warning symbol. Details SHALL show every other inspector line and control, and stays open for the session once chosen. On iOS and iPadOS, a map tap while a town center's market shows SHALL close Details and then select as any map tap does. A button in the callout that is off SHALL be drawn clearly lighter than one that works, its text still readable on the paper. On iOS and iPadOS, Details and Demolish SHALL take taps, and give VoiceOver a frame, at least 44 points wide and tall, without changing how the callout looks and without one covering another's. A Demolish that demolishes without asking (see "Demolish asks first") MUST take no tap outside the card; in two rows it is then as tall as the card's padding and the gap between the rows allow, about 30 points. The callout SHALL offer Demolish for the player's buildings, which demolishes the selected tile as in "Demolish asks first" and clears the selection once the demolish command is enqueued.

#### Scenario: A button that is off is faded
- **WHEN** a town center holds none of a good its market buys, or the treasury can't pay for "Clear ruins" or "Commission art"
- **THEN** the button is drawn lighter than it is while it works

#### Scenario: A callout button has a 44 point target
- **WHEN** the callout's footer is in one row, or in two, and Demolish asks first
- **THEN** Details and Demolish each take taps in an area of at least 44 by 44 points, and no two areas overlap

#### Scenario: A Demolish that does not ask stays inside the card
- **WHEN** the callout shows ruins or a burning building, or a road away from iPhone
- **THEN** Demolish takes no tap outside the card, in an area 44 points tall in one row and about 30 in two

#### Scenario: A warning does not move the callout's buttons
- **WHEN** a house's callout is open beside or below its building, or above it with room to grow or a list to give, and its shortage warning appears, goes and appears again
- **THEN** Details and Demolish stay where they were, and the card grows and shrinks above them

#### Scenario: A banner from the top leaves the callout's buttons
- **WHEN** a house's callout is open and a session banner comes up above its footer and goes again
- **THEN** Details and Demolish stay where they were

#### Scenario: A banner from the top lies over a list with buttons
- **WHEN** the town center's market or a port's callout is open and a session banner comes up over its top and goes again
- **THEN** the card's top and the rows of its list stay where they were

#### Scenario: A banner along the bottom moves the callout up
- **WHEN** a session banner along the bottom reaches the footer of an open callout
- **THEN** the footer stands above the banner, Demolish takes no tap where another button was, and the buttons are back when the banner goes

#### Scenario: A callout is not moved onto its own building
- **WHEN** a house's callout stands above the house, with its warning already showing or less than 90 points under the free area's top
- **THEN** it stands where it would without any room kept above it

#### Scenario: Callout title and key lines
- **WHEN** the player selects a peasant house with 2 of 4 residents
- **THEN** the inspector title is "House", its tier is "Peasants", its residents fill is one half, its key lines start with "Residents: 2/4", it shows a food need chip and it has no "Needs:" line

#### Scenario: Callout key lines for other buildings
- **WHEN** the player selects a lumberjack hut
- **THEN** its key lines start with its "State:" and "Road:" lines

#### Scenario: Callout names what stops a building
- **WHEN** the player selects a farm with no road beside it
- **THEN** the inspector's problem is "No road: connect it to a road" and its last key line is "Problem: No road: connect it to a road"

#### Scenario: Problem text for every building issue
- **WHEN** the inspector describes each building issue
- **THEN** no route to storage reads "Its road doesn't reach a warehouse or the town center", no trees in reach reads "No forest within 2 tiles: build a forester beside it", no room to plant reads "No open grass within 2 tiles to plant", missing wood and grain reads "Waiting for wood, grain" and output stuck on bread reads "Output stuck: no room for bread"

#### Scenario: Callout flips at the edge
- **WHEN** a 220 by 120 point callout is placed for a building 14 points from the right edge of an 844 by 390 point view in the rail layout
- **THEN** the callout sits left of the building

#### Scenario: Callout stays on screen
- **WHEN** a 220 by 120 point callout that cannot warn is placed for a building at the top of the free area in the rail layout
- **THEN** the callout's top edge sits on the free area's top edge

#### Scenario: Callout clears the open stocks tray
- **WHEN** the stocks tray is open and the player selects a building
- **THEN** the callout does not overlap the tray

#### Scenario: A map tap closes the town market
- **WHEN** the town center's Details are open on an iPhone and the player taps the map
- **THEN** Details are closed, the tapped tile is selected and no command is enqueued

#### Scenario: Demolish from the callout
- **WHEN** the player selects their house, taps Demolish in the callout and confirms
- **THEN** a demolish command for the house's tile is enqueued and nothing is selected

#### Scenario: Callout names the next tier's needs

- **WHEN** the player selects a citizens' house in a Northern European town, then a peasants' house, then a merchants' house
- **THEN** the first two have the key lines "Next: Merchants need bread, tools, beer" and "Next: Citizens need planks", and the merchants' house has no "Next:" line

### Requirement: The inspector warns of a house about to decline

For a house with a `.runningShort(good, intervals:, grace:)` issue, the inspector's "Problem:" line SHALL read "Short of <good>: residents will leave" during the grace and "Short of <good>: residents are leaving" once the intervals have reached the grace. The text MUST NOT carry a count, so the building-problem banner names it once, not at every interval. Details SHALL list a "Short of <good>:" line with the intervals the need has been short out of the house's grace, never more than the grace.

#### Scenario: Problem text names the coming decline
- **WHEN** the inspector describes `.runningShort(.tools, intervals: 1, grace: 3)` and `.runningShort(.tools, intervals: 3, grace: 3)`
- **THEN** they read "Short of tools: residents will leave" and "Short of tools: residents are leaving"

#### Scenario: Details never counts past the grace
- **WHEN** the player selects a merchant house short of tools for 5 intervals with a grace of 3
- **THEN** its bullets contain "Short of tools: 3 of 3 intervals"

#### Scenario: Details counts the intervals
- **WHEN** the player selects a merchant house short of tools for 2 of its 3 intervals
- **THEN** its bullets contain "Short of tools: 2 of 3 intervals"

### Requirement: Demolish asks first

Demolishing one of the player's standing buildings other than a road SHALL ask for a confirmation before any command is enqueued: the demolish tool's tap or click, the tile menu's Demolish, the inspector callout's Demolish and the Apple TV remote's select all go through it. The confirmation SHALL be titled "Demolish <building>?" and say "You get <refund> back.", or "You get nothing back." when the refund is $0, with a destructive Demolish button and Cancel. Confirming SHALL enqueue the demolish command for the tile; cancelling SHALL enqueue nothing. A tap on a road, ruins or a burning building SHALL demolish it at once, without a confirmation, except that on iPhone demolishing the player's own road by a tap, the tile menu or the inspector callout SHALL ask like a drag of one tile. Dragging the demolish tool SHALL demolish only what needs no confirmation, except that on iPhone a drag MUST NOT remove a road before the player confirms: the road tiles it crosses are outlined as a threatened area, and when the finger lifts one confirmation titled "Demolish <count> road tiles?" ("Demolish Road?" for one tile) names the refund for the whole stretch. Confirming SHALL enqueue a demolish command for each tile. A drag that a second finger or the system takes away SHALL drop the marks and ask nothing. Ruins and burning buildings under a drag go at once on every platform. While the confirmation is open on Apple TV, the remote SHALL belong to it, and SHALL return to the map when it closes.

On iPad, Mac and Apple TV the confirmation SHALL be a system dialog. On iPhone it SHALL be a card that takes the place of the tool strip and the thumb bar, 372 points wide at the bottom right in landscape, with Cancel and Demolish side by side, or stacked where they do not fit. The map MUST NOT be dimmed, and it SHALL pan so that the card covers none of the marked tiles; a stretch taller than the free screen keeps the tile marked last in view. Until the question is answered no other control or map input SHALL act, and VoiceOver SHALL move to the question when it opens. Its text SHALL follow Dynamic Type without a cap, scrolling where it does not fit.

#### Scenario: Demolishing a standing building asks first

- **WHEN** the player taps their sawmill with the demolish tool
- **THEN** no command is enqueued and the confirmation reads "Demolish Sawmill?" and "You get $60 back."

#### Scenario: The iPhone asks where the thumb bar was

- **WHEN** a demolish needs a confirmation on an iPhone, or on an iPad
- **THEN** the iPhone shows the card in place of the thumb bar, and the iPad shows the dialog

#### Scenario: The marked tiles stay clear of the question

- **WHEN** an iPhone player drags the demolish tool over road tiles that the card would cover, in portrait or landscape
- **THEN** the map pans until every marked tile shows outside the card

#### Scenario: Confirming demolishes, cancelling keeps the building

- **WHEN** the player confirms the sawmill's demolish confirmation, or cancels it
- **THEN** confirming enqueues a demolish command for the sawmill's tile, and cancelling enqueues nothing and closes the confirmation

#### Scenario: Roads, ruins and burning buildings go at once

- **WHEN** the player taps ruins or a burning building with the demolish tool, or a road on the Mac, iPad or Apple TV
- **THEN** a demolish command for the tile is enqueued without a confirmation

#### Scenario: A tap on a road asks on iPhone

- **WHEN** on iPhone the player taps their road with the demolish tool
- **THEN** no command is enqueued, the tile is outlined and the card reads "Demolish Road?" with the refund

#### Scenario: Dragging the demolish tool skips standing buildings

- **WHEN** on the Mac, iPad or Apple TV the player drags the demolish tool over a road and a sawmill
- **THEN** a demolish command is enqueued for the road only and no confirmation opens

#### Scenario: Dragging over roads on iPhone asks once for the stretch

- **WHEN** on iPhone the player drags the demolish tool over three road tiles and lifts
- **THEN** no command is enqueued and one confirmation reads "Demolish 3 road tiles?" with their refund

#### Scenario: Confirming the stretch demolishes it, cancelling keeps every road

- **WHEN** the player confirms the stretch's confirmation, or cancels it
- **THEN** confirming enqueues a demolish command for each of its tiles, and cancelling enqueues nothing

#### Scenario: The stretch is outlined until it is answered

- **WHEN** a demolish drag on iPhone has crossed road tiles
- **THEN** they are outlined while the finger drags and while the confirmation is open, and no longer once it is answered

#### Scenario: The remote moves to the demolish confirmation

- **WHEN** on Apple TV the player selects their sawmill with the demolish tool armed, and then the confirmation closes
- **THEN** the remote leaves the map while the confirmation is open and returns to the map once it closes

### Requirement: Parchment panels

The inspector callout and its pointer, the build drawer, the Statistics sheet and the history and age banners SHALL share one parchment surface: paper #EDDDB3, a 2-point edge #6B4A29 and ink #3D2914, with panel titles in the system serif design. Parchment panels SHALL draw in the light appearance whatever the system appearance, so their text keeps its contrast on the paper. The build rail, the status pill, the HUD buttons and the minimap SHALL stay on glass.

#### Scenario: Shared parchment colours
- **WHEN** the parchment style is read
- **THEN** its paper is #EDDDB3, its edge #6B4A29 and its ink #3D2914

#### Scenario: Parchment in dark mode
- **WHEN** the system appearance is dark and the inspector callout shows
- **THEN** the callout draws on the same paper with dark ink

### Requirement: Callout shows goods as icons

The inspector callout's header SHALL show the building's picture beside its name. A house's needs SHALL show as one chip per need of its tier, in the tier's order, each with the good's icon and name, and a need the house lacks SHALL be marked short; the chips take the place of the "Needs:" key line. A producer SHALL show its recipe as its inputs' icons, an arrow, and its outputs' icons, each with the amount per cycle. A building's problem SHALL show as an alert with a warning symbol. VoiceOver SHALL read each chip as the good's name followed by "met" or "short".

#### Scenario: Need chips for a house
- **WHEN** the player selects a citizens' house in a Northern European town that has food but no planks
- **THEN** the inspector's need chips are food met and planks short, in that order

#### Scenario: Recipe for a bakery
- **WHEN** the player selects a bakery
- **THEN** the inspector's recipe takes flour and makes bread, in the amounts the production catalog gives

#### Scenario: No recipe for a house
- **WHEN** the player selects a house
- **THEN** the inspector has no recipe

### Requirement: Drawer tiles show what they make

A build drawer tile for a building with a production recipe SHALL show the icon of the recipe's first output in its top-trailing corner. A building with no recipe, such as a house, a road or a forester, SHALL show no badge.

#### Scenario: Output badge on drawer tiles
- **WHEN** the Gather drawer shows a lumberjack hut and a forester
- **THEN** the lumberjack hut's tile shows wood and the forester's tile shows no badge

### Requirement: The game names the good a family moved down for

When the simulation reports that a good cost a family its standing, the game SHALL show the banner of "A family moved back down", with a cross, naming the good and what the player can do. Its one button, "Build a <building>", SHALL open the build tray or drawer at the building that makes the good, over the fallen family's house, without arming it: the sawmill, the bakery, the toolsmith, the weaver, or the culture's luxury producer. While that building can't be built, the banner SHALL have no button. Like the other notes it SHALL wait while a panel or another banner has the player's attention, and SHALL NOT show once a store or the fallen house holds the good, a route brings it, or the family has moved up again.

#### Scenario: The banner names the good and the way out
- **WHEN** a family falls back for want of bread
- **THEN** the banner reads "There is no bread left. Build a bakery, and check that it gets flour." with "Build a bakery"

#### Scenario: The button opens the build tray
- **WHEN** the player taps "Build a bakery"
- **THEN** the build tray or drawer opens at the bakery

#### Scenario: A building not yet open gets no button
- **WHEN** the banner is about tools and the toolsmith isn't researched
- **THEN** it has its cross and no button

#### Scenario: A good back in the store silences the banner
- **WHEN** a store holds bread by the time the banner could show
- **THEN** no banner is shown
