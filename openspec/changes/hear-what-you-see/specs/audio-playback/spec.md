## ADDED Requirements

### Requirement: A missing connection never stops the app

Before a player node is scheduled or started, the engine SHALL check that it has a way to the main mixer, and SHALL wire a missing part again. A sound that still has none SHALL be left out and logged.

#### Scenario: A sound whose way was lost is wired again
- **WHEN** a mixer on a sound's way has lost its connection before the sound starts
- **THEN** the sound is heard and the app keeps running

#### Scenario: Mono and stereo loops are all heard
- **WHEN** mono and stereo workshop loops and the harbour bed start, in either order, on an engine that ran with nothing to play, and again after it stopped and started
- **THEN** every one of them is in the output

### Requirement: Workshops are heard by their place on screen

A building loop's level and side SHALL follow where the camera shows its building. A half-view is the distance from the middle of the view to its edge; the view SHALL count as no smaller than 128 points at zoom 1 from middle to edge. The level SHALL be full within a quarter of a half-view, fall steadily in decibels to -12 dB at the edge, and reach silence 1.6 half-views out. From zoom 0.9 down to 0.35 single loops SHALL fade out. A loop SHALL lean toward its side of the screen, short of hard left or right. A loop that opted out of placing, or whose place is unknown, SHALL play in the middle at its own level. Changes SHALL glide over 0.25 seconds.

#### Scenario: Level falls from the middle of the view to silence beyond it
- **WHEN** a workshop is in the middle, part way out, at the edge, and beyond 1.6 half-views
- **THEN** it is full, quieter, 12 dB down and silent

#### Scenario: A workshop's side and level follow its place on screen
- **WHEN** workshops are right, left and down the screen from the middle
- **THEN** they are heard right, left and centred, and quieter than in the middle

#### Scenario: Zooming in hears what you look at
- **WHEN** the player zooms in
- **THEN** workshops that are now off screen are silent, and the neighbour is still heard

#### Scenario: Zooming out leaves single workshops behind and keeps nature
- **WHEN** the player zooms out to 0.35 or further
- **THEN** no single workshop is heard and nature plays at its level

#### Scenario: A loop without a place plays in the middle at its own level
- **WHEN** a loop has opted out of placing or no position is known
- **THEN** it plays centred at its own volume

### Requirement: Loop players follow the buildings in view

The cue player SHALL keep at most one loop player per entity, so two workshops of one kind play two loops, each at its own building. When the coordinator stops an entity's loop (a stop cue, or the entity leaving the snapshot), the cue player MUST stop and detach that entity's player. At most `loopsPerSound` (2 in the shipped bindings) of them SHALL play the same file, and at most 8 loops at once: the loudest by their place on screen, with loops that have no place after those that do. A silent loop SHALL hold no player. A loop SHALL take a level of -28 dB to get a player and keep it down to -48 dB, and a playing loop SHALL count 3 dB louder than it is, so a building at the edge of silence or of another's level doesn't start and stop its player. The choice SHALL be made again whenever a loop starts or stops and whenever the view changes. A loop SHALL fade in when it starts and fade out before its player is released, over 0.25 seconds. Players SHALL be attached, started, faded and released off the main thread.

#### Scenario: Two workshops of one kind each get a loop
- **WHEN** loops start for sawmills E1 and E2
- **THEN** both are chosen to play, keyed by E1 and E2

#### Scenario: A stop reaches the cue player
- **WHEN** the coordinator stops the loop of entity E
- **THEN** its stop handler is called with E

#### Scenario: A stopped loop's player is released
- **WHEN** entity E's loop starts twice, is stopped, and starts again
- **THEN** one voice played, was stopped and released, and the restart made a new voice

#### Scenario: Moving the view re-chooses the loops
- **WHEN** ten loops play near tile (0, 0) and the view moves to (20, 0)
- **THEN** the quietest of those playing stop and the ones now nearest the middle start

#### Scenario: A demolished workshop's loop stops
- **WHEN** a sawmill's loop plays and the next snapshot no longer holds the sawmill
- **THEN** its voice is stopped and released

#### Scenario: A playing loop holds its place near the boundary
- **WHEN** a loop that is not playing is a little louder than a playing one, with room for one loop
- **THEN** the playing loop keeps playing, and only a clearly louder one replaces it

#### Scenario: A workshop at the edge of silence does not start and stop
- **WHEN** a loop's level moves to and fro just above silence
- **THEN** it starts only above -28 dB and stops only below -48 dB

#### Scenario: At most two of one workshop loop
- **WHEN** four sawmills and one mill want to play
- **THEN** the two loudest sawmills and the mill are chosen

#### Scenario: Only the loudest loops play
- **WHEN** ten loops of different levels want to play
- **THEN** the 8 loudest are chosen

### Requirement: A town seen from above murmurs

As single workshop loops fade out with zoom, one bed SHALL take their place: a town heard from above, made in code like every other sound, soft, with no recognisable beat and unlike any workshop's loop. Its level SHALL grow with the square root of the working workshops in view, each counted by its place, and be full at twelve. It SHALL play on the workshops' bus, so it follows their volume and goes quiet with them when the game is paused. It SHALL move by at most 0.5 per second, and take -28 dB to start and stop below -48 dB.

#### Scenario: A town seen from above murmurs
- **WHEN** a working town is seen at zoom 1, in between, and at zoom 0.25
- **THEN** the murmur is silent, part way up, and full

#### Scenario: The more work in view, the louder the murmur
- **WHEN** no, three, thirty, or only off-screen workshops work
- **THEN** the murmur is silent, half, full, and silent

#### Scenario: The murmur comes and goes without a jump
- **WHEN** work comes into view and leaves it
- **THEN** the murmur's gain glides

#### Scenario: A faint murmur does not start and stop
- **WHEN** its level moves to and fro just above silence
- **THEN** it starts only above -28 dB and stops only below -48 dB

#### Scenario: The murmur plays with the workshops
- **WHEN** the murmur starts
- **THEN** its player feeds the loop bus

#### Scenario: The shipped bindings name the murmur
- **WHEN** the shipped bindings are loaded
- **THEN** they name the murmur, and its file is bundled

#### Scenario: The town's murmur is steady and has no beat
- **WHEN** the murmur's loudness is followed through its loop
- **THEN** it neither swells nor drops out, and it repeats at no pace

### Requirement: Stereo beds lean to neither side

A stereo bed's left and right SHALL be within 0.5 dB of each other over its whole loop, so what stands in the middle of the screen is heard there. The smithy's anvil stands a little to the right and MAY be within 1 dB.

#### Scenario: No stereo bed leans to one side
- **WHEN** each stereo bed's left and right are measured over its whole loop
- **THEN** they are within 0.5 dB, and the smithy's within 1 dB

## MODIFIED Requirements

### Requirement: Per-bus volume control

`AudioEngine` SHALL expose per-bus volume setters in the 0.0–1.0 range and a master mute toggle. Setting any volume or toggling mute MUST NOT crash the engine, MUST take effect within one audio render cycle, and MUST persist via the settings layer. A volume or mute set in the settings SHALL apply to the running mix at once, and so SHALL values pulled from iCloud. The music volume also sets the `loop` bus, and the SFX volume the `ambient` bus.

#### Scenario: Volume change applies within one render cycle
- **WHEN** the music bus volume is set to 0.5
- **THEN** the next audio render cycle plays the music bus at half amplitude

#### Scenario: Global mute silences all buses
- **WHEN** `engine.isMuted` is set to true
- **THEN** every bus produces no audible output regardless of its individual `outputVolume`, until mute is cleared

#### Scenario: Mute and both sliders act at once
- **WHEN** a volume or mute is changed in the settings while the game runs
- **THEN** every bus follows without a relaunch

#### Scenario: Muting silences spatial loops
- **WHEN** the engine is muted and a tone plays on the loop bus
- **THEN** the rendered output is silent

#### Scenario: Volume settings persist
- **WHEN** the user sets the music volume to 0.3 and relaunches the app
- **THEN** the music bus starts the next session at 0.3

### Requirement: Spatial audio settings

The settings SHALL offer a spatial audio toggle (`audio.spatialEnabled`, default true) that takes part in `AudioSettingsSync`. Off, every loop plays in the middle; how loud it is still follows the screen. Toggling it SHALL place what already plays again. Every bus SHALL connect to the main mixer either way.

#### Scenario: Spatial toggle persists
- **WHEN** the user disables spatial audio and relaunches the app
- **THEN** the next session starts with `spatialAudioEnabled = false`

#### Scenario: Spatial toggle synced to other device
- **WHEN** the user disables spatial audio on one device and a second device pulls cloud settings
- **THEN** the second device's `AudioSettings.spatialAudioEnabled` reads false

#### Scenario: Default settings enable spatial audio
- **WHEN** the app is launched with empty UserDefaults
- **THEN** `AudioSettings.spatialAudioEnabled` reads true

#### Scenario: With spatial audio off a loop stays in the middle
- **WHEN** a workshop right of the middle plays with spatial audio off
- **THEN** both ears hear it alike

#### Scenario: Toggling spatial audio places what plays again, once
- **WHEN** the toggle changes
- **THEN** playing loops are placed again, and setting the same value again does nothing

#### Scenario: Every bus goes straight to the main mixer, with spatial audio on or off
- **WHEN** an engine starts with spatial audio on or off
- **THEN** every bus connects to the main mixer

### Requirement: Ambient beds follow season and shore

When the bindings' `ambient` section names a bed per season (`seasons`) and a `coast` bed, the ambience SHALL follow the game's context:

- **Season.** The current season's bed SHALL have a target gain of 1 minus half the sea share. The other seasons' beds SHALL target 0.
- **Shore.** The sea share is the fraction of tiles within 6 tiles of the middle of the view that are water. The coastal bed SHALL target the sea share times 1.5, at most 1.
- **Zoom.** Above zoom 1 the season and coast beds SHALL step back, to 3 dB down at the closest zoom. At zoom 1 and further out they play as above.
- **Glide.** The season and coast gains SHALL move toward their targets by at most 0.25 per second of wall-clock time, so a full crossfade takes 4 seconds. The audio layer SHALL drive the glide from its own 10 Hz timer, so the pace is the same at every game speed and while the game is paused.
- **Start and stop.** A bed SHALL start silent when its target first rises above 0, and stop once its gain has fallen back to 0.
- **No snapshot yet.** Until the first snapshot arrives, the ambience SHALL stay silent.
- **Session end.** When the game session ends, every bed SHALL stop and the scene SHALL forget the season, sea share, view and snapshot. This overrides, for seasonal beds, the earlier rule that the ambient bed keeps playing at session end.
- **No view.** With no view, the sea share SHALL be 0.
- **Fallback.** An `ambient` section without `seasons` SHALL keep the single-track behaviour.

#### Scenario: Seasons crossfade
- **WHEN** the season turns from autumn to winter, inland
- **THEN** after 2 seconds the autumn and winter beds are both at 0.5, and after 4 seconds autumn has stopped and winter plays at 1

#### Scenario: Crossfades keep their pace at any game speed
- **WHEN** the season turns while the game runs at 1×, at 3×, or is paused
- **THEN** after 2 seconds of wall-clock time the new season's bed is at 0.5 in each case

#### Scenario: Session end stops the beds
- **WHEN** the summer and coastal beds play and the session ends
- **THEN** both stop, and no bed starts again until the next game's snapshot

#### Scenario: The shore brings in the surf
- **WHEN** the view moves to a tile where half the surrounding tiles are water, in summer
- **THEN** the coastal bed targets 0.75 and the summer bed 0.75

#### Scenario: Nature steps back a little close in
- **WHEN** the player zooms out to 0.25, and then in to 4
- **THEN** nature plays as at zoom 1 when out, and 3 dB down when in

#### Scenario: Ambience waits for the world
- **WHEN** time passes before any snapshot arrives
- **THEN** no bed starts

## REMOVED Requirements

### Requirement: Environment node on the loop bus
**Reason**: Loops are placed by the game from the screen, mono and stereo alike.
**Migration**: None.

### Requirement: Spatialized loop playback
**Reason**: Replaced by "Workshops are heard by their place on screen".
**Migration**: A cue's `spatialize` field keeps its meaning.

### Requirement: Listener position from camera
**Reason**: Replaced by the view reaching the audio layer, see `rendering-2_5d`.
**Migration**: `AudioStack.setCameraView` replaces `setListenerPosition`.

### Requirement: Loop players follow their buildings
**Reason**: Replaced by "Loop players follow the buildings in view".
**Migration**: None.
