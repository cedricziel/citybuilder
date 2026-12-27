## ADDED Requirements

### Requirement: Silent while the app is out of sight

While the app is out of sight the audio engine SHALL not run, and nothing SHALL start it. Out of sight means in the background on iOS, iPadOS and tvOS, and hidden or with no window on screen on macOS. Going out of sight SHALL fade out briefly and pause the engine only once silence has rendered. On return the engine SHALL start, if sound is on or it was running or asked for, and fade in from silence over half a second of clock time. Whenever the engine runs again after a real stop (an interruption, an output change, a system stop while away), every loop, music track and ambient bed SHALL be scheduled again, so that it is heard and not merely reported as playing.

#### Scenario: The background stops the engine

- **WHEN** the app goes out of sight while sound plays, and a cue or an interruption asks for the engine
- **THEN** the engine stays stopped

#### Scenario: Sound returns with a short fade

- **WHEN** the app returns and the engine ran before
- **THEN** it runs again and fades in from silence over half a second

#### Scenario: An engine that was off stays off on return

- **WHEN** the app returns muted, and the engine was neither running nor asked for
- **THEN** it stays stopped

#### Scenario: An interruption while away leaves the engine to the return

- **WHEN** an interruption begins and ends while the app is out of sight
- **THEN** the engine starts only on return

#### Scenario: A loop that joins while away plays on return

- **WHEN** a loop is asked to play while the app is out of sight
- **THEN** it plays on return

#### Scenario: A Mac window behind others keeps its sound

- **WHEN** the Mac game's window is covered or not in front
- **THEN** its sound plays, and it is silent once the app is hidden or no window is on screen

#### Scenario: Sound is heard again after a return

- **WHEN** a workshop loop, music or an ambient bed plays, and the app goes out of sight and returns
- **THEN** the engine's output carries it again

#### Scenario: Sound is heard again after the system stopped the engine while away

- **WHEN** the system stops the engine while the app is out of sight, and the app returns
- **THEN** the engine's output carries what played before

#### Scenario: Sound is heard again after an interruption

- **WHEN** an interruption stops the engine and ends
- **THEN** the engine's output carries what played before

#### Scenario: Sound is heard again after an output change

- **WHEN** the system stops the engine for an output change and it starts again
- **THEN** the engine's output carries what played before

#### Scenario: A return starts from silence

- **WHEN** the app returns while something plays
- **THEN** every sample before the fade moves is silent

#### Scenario: An interruption without a resume hint still ends in sound

- **WHEN** an interruption stops the engine while the app is away, nothing asks for it again, and the app returns with sound on
- **THEN** the engine runs

#### Scenario: A fade takes its time, however late its steps run

- **WHEN** a fade's steps run later than planned
- **THEN** it still ends after its time by the clock

#### Scenario: An effect played while muted is not scheduled

- **WHEN** an effect is cued while the game is muted or its bus volume is zero
- **THEN** no player is given it

#### Scenario: An effect cued as the return fade starts is not scheduled

- **WHEN** an effect is cued while the output is below half of full, early in the fade of a return
- **THEN** no player is given it

### Requirement: A paused game quietens its work

While the game stands still, the building loops SHALL fade out over half a second, and fade back when it runs again. Music, ambient beds and interface sounds SHALL play on. The player's volumes and mute SHALL apply throughout.

#### Scenario: A paused game fades its workshops out and back

- **WHEN** the game is paused and resumed
- **THEN** the loop bus fades to silence and back, and the music and ambient buses keep their volume

#### Scenario: The player's volume and mute win over a fade

- **WHEN** the player changes the volume or mutes while the game is paused
- **THEN** the workshops stay silent, and after resuming they play at the player's setting

#### Scenario: The session reports when it stands still

- **WHEN** the game is paused or resumed
- **THEN** the game session tells the audio layer on its next timer firing
