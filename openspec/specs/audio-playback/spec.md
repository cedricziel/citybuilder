# audio-playback Specification

## Purpose
TBD - created by archiving change add-audio-foundation. Update Purpose after archive.
## Requirements
### Requirement: CityAudio package boundary

The audio layer SHALL live entirely inside a new `CityAudio` Swift package under `Packages/CityAudio`. `CityAudio` MUST import only `Foundation`, `AVFoundation`, and `CityCore`. It MUST NOT be linked by the headless `citybuilder-cli` target. It MUST be linked by `CitybuilderiOS` and `CitybuilderMac`.

#### Scenario: CLI does not link audio

- **WHEN** the `citybuilder-cli` target is built and its load commands are inspected (`otool -L` on macOS)
- **THEN** neither `CityAudio` nor `AVFoundation` appears among its linked dependencies

#### Scenario: App targets link audio

- **WHEN** the `CitybuilderiOS` and `CitybuilderMac` targets are built
- **THEN** both link `CityAudio` and resolve `AVFoundation` symbols

### Requirement: Four-bus mixer engine

`CityAudio` SHALL expose an `AudioEngine` type wrapping `AVAudioEngine` with exactly four named mixer buses connected to the engine main output: `music`, `sfx`, `loop`, and `ambient`. Each bus MUST be an `AVAudioMixerNode` whose `outputVolume` is independently settable. The engine MUST NOT be initialized at app launch; it MUST be lazy-initialized on the first cue request.

#### Scenario: Engine has four buses

- **WHEN** the `AudioEngine` is initialized
- **THEN** `engine.bus(.music)`, `engine.bus(.sfx)`, `engine.bus(.loop)`, and `engine.bus(.ambient)` all return distinct `AVAudioMixerNode` instances, each connected to the engine's main mixer

#### Scenario: Engine lazy-initializes on first cue

- **WHEN** the app launches and no audio event has yet been consumed
- **THEN** the underlying `AVAudioEngine.isRunning` is false, no audio file has been opened, and the audio session category has not yet been set

#### Scenario: Engine starts on first cue

- **WHEN** the first `WorldEvent` is dispatched to the `AudioCoordinator` and the binding exists
- **THEN** the underlying `AVAudioEngine.isRunning` becomes true and the cue plays

### Requirement: Restart after a configuration change

When the output hardware changes, the system stops the engine. `AudioEngine` SHALL start it again as a new run if the game had not stopped it. The notification's poster MUST NOT wait for the main thread, so an engine call on the main thread cannot deadlock with it. A change handled late MUST be harmless: after the game stopped or released the engine it does nothing, and two changes in a row start it once.

#### Scenario: A change posted while the main thread is busy never waits for it
- **WHEN** the change is posted from a background queue while the main thread is held
- **THEN** the post returns, and the engine runs again once the main thread is free

#### Scenario: A change handled after the game stopped the engine leaves it stopped
- **WHEN** the game stops the engine after the change is posted and before it is handled
- **THEN** the engine stays stopped

#### Scenario: Two changes in a row start the engine once
- **WHEN** two changes are posted before either is handled
- **THEN** the engine starts once

#### Scenario: A change handled after the engine's release does nothing
- **WHEN** the engine is released before the change is handled
- **THEN** nothing keeps it alive

### Requirement: Bindings file maps events to cues

`CityAudio` SHALL load a JSON `bindings.json` at startup that maps `WorldEvent` case names to an array of candidate cues. Each cue MUST specify a relative file path under `Resources/Audio/`, the target bus (`music` | `sfx` | `loop` | `ambient`), an optional `volume` (0.0–1.0), and an optional `loop` flag. When more than one cue is bound to the same event, the engine MUST pick one at random per dispatch using a non-deterministic RNG (audio playback is presentation-only and does not need to be deterministic).

The bindings file MUST be valid even when some events have no entry — an event with no binding plays silently and is logged at debug level.

#### Scenario: Bound event plays its cue

- **WHEN** a `WorldEvent.buildingPlaced` is dispatched and `bindings.json` contains one cue file for that event
- **THEN** the engine schedules and plays that file on the configured bus within one audio render cycle

#### Scenario: Unbound event is silent

- **WHEN** a `WorldEvent.bankruptcyWarning` is dispatched and `bindings.json` contains no entry for that event
- **THEN** no audio is played, no error is raised, and the dispatch is recorded as a "missing binding" debug log entry

#### Scenario: Multiple cues pick one at random

- **WHEN** an event has three candidate cues bound to it and is dispatched 100 times
- **THEN** more than one of the three cues is observed to play across the 100 dispatches

#### Scenario: Malformed bindings fail loudly at load

- **WHEN** `bindings.json` references a file that does not exist in `Resources/Audio/`
- **THEN** engine initialization throws a descriptive error naming the offending entry, and the app falls back to silent operation (no crash)

### Requirement: Manifest file declares license metadata

Every audio file shipped in `Resources/Audio/` SHALL have an entry in `Resources/Audio/manifest.json`. Each entry MUST include: `path` (matching the file location), `title`, `author`, `source` (URL string), and `license` (one of `"CC0"`, `"CC-BY-3.0"`, `"CC-BY-4.0"`, `"Pixabay-Content"`, or a freeform string for proprietary sources). For non-CC0 licenses, the entry MUST also include an `attribution` field with the exact text to display in the credits screen.

#### Scenario: Manifest has an entry for every audio file

- **WHEN** the CI check `scripts/check-audio-manifest.sh` walks `Resources/Audio/*.{mp3,m4a,caf,wav,aac}` (excluding `_candidates/`)
- **THEN** every file path is present as a `path` value in `manifest.json`, and the check exits 0

#### Scenario: Manifest catches orphaned files

- **WHEN** an audio file is added to `Resources/Audio/` without a corresponding manifest entry
- **THEN** `scripts/check-audio-manifest.sh` exits non-zero and prints the offending path

#### Scenario: CC-BY entries require attribution text

- **WHEN** a manifest entry has `"license": "CC-BY-3.0"` and no `attribution` field
- **THEN** the manifest validator rejects the file with an error naming the entry

### Requirement: Credits view reads the manifest

CityUI SHALL render a `CreditsView` that loads `manifest.json` and shows one section per audio entry, including title, author, license, and (when present) a tappable source URL. Entries with `license == "CC0"` MUST NOT require attribution display, but MUST still be listed. The view MUST be reachable from the existing Settings surface.

#### Scenario: Every manifest entry appears in credits

- **WHEN** the credits view is presented
- **THEN** every entry in `manifest.json` is rendered as a row with at least its `title` and `license` visible

#### Scenario: CC-BY entries show attribution text

- **WHEN** the credits view renders an entry with `license == "CC-BY-3.0"` and an `attribution` field
- **THEN** the attribution text is visible in that row

### Requirement: Per-bus volume control

`AudioEngine` SHALL expose per-bus volume setters in the 0.0–1.0 range and a master mute toggle. Setting any volume or toggling mute MUST NOT crash the engine, MUST take effect within one audio render cycle, and MUST persist via the settings layer. A volume or mute set in the settings SHALL apply to the running mix at once, and so SHALL values pulled from iCloud. The music volume also sets the `loop` bus, and the SFX volume the `ambient` bus. Spatial loop players connect to the environment node itself, so the `loop` volume and mute SHALL apply to that node too.

#### Scenario: Volume change applies within one render cycle

- **WHEN** the music bus volume is set to 0.5
- **THEN** the next audio render cycle plays the music bus at half amplitude

#### Scenario: Global mute silences all buses

- **WHEN** `engine.isMuted` is set to true
- **THEN** every bus produces no audible output regardless of its individual `outputVolume`, until mute is cleared

#### Scenario: Mute and both sliders act at once

- **WHEN** a volume or mute is changed in the settings while the game runs
- **THEN** every bus and the environment node follow without a relaunch

#### Scenario: Muting silences spatial loops

- **WHEN** the engine is muted and a tone plays into the environment node
- **THEN** the rendered output is silent

#### Scenario: Volume settings persist

- **WHEN** the user sets the SFX volume to 0.3 and relaunches the app
- **THEN** the SFX bus volume is restored to 0.3 on next launch

### Requirement: Loop lifecycle keyed by EntityID

Cues marked `loop = true` SHALL be associated with the `EntityID` carried by the originating event. Starting a loop MUST be idempotent — dispatching the same loop-starting event for the same entity twice MUST NOT spawn a second player. Stopping a loop MUST require an explicit stop signal (a corresponding "stop" event, or a coordinator-side teardown when the entity leaves the snapshot).

#### Scenario: Repeat start does not stack

- **WHEN** an event that starts a loop for entity E is dispatched, then dispatched again before any stop signal
- **THEN** exactly one player plays for entity E

#### Scenario: Stop signal halts the loop

- **WHEN** the coordinator dispatches the loop-stop for entity E
- **THEN** the player for entity E is stopped, detached from its bus, and its resources released within one audio render cycle

#### Scenario: Phase 1 has no loop bindings

- **WHEN** the initial `bindings.json` shipped in this change is loaded
- **THEN** no cue has `loop = true` (loops are introduced in a later change)

### Requirement: Music shuffle policy

When more than one track is bound to the ambient-music slot, the engine SHALL pick the next track using shuffle with the no-repeat-within-last-two rule. With exactly one track bound, the track MUST loop seamlessly with a configurable optional gap (default 30 seconds of silence between repeats).

#### Scenario: Single track loops with default gap

- **WHEN** Phase 1 ships with one music track bound and no gap override
- **THEN** the track plays, then 30 seconds of silence, then plays again, indefinitely

#### Scenario: Three tracks avoid recent repeats

- **WHEN** three tracks are bound and the playlist plays 30 selections
- **THEN** no track is played twice within any window of three consecutive picks

### Requirement: Missing audio file is silent, not fatal

If a cue's file is missing at runtime (deleted, corrupted, or never bundled in this build configuration), the engine MUST log the failure and continue. It MUST NOT throw to the caller, crash the app, or stop the engine.

#### Scenario: Deleted file plays silently

- **WHEN** a cue references `placement-thunk.caf` and that file is not present in the resource bundle
- **THEN** dispatching the event logs an error and produces no audible output, and subsequent events continue to play normally

### Requirement: iCloud-synced audio settings

Three settings keys SHALL be persisted and synced via the CloudKit key-value store: `audio.musicVolume` (Double, 0.0–1.0), `audio.sfxVolume` (Double, 0.0–1.0), `audio.muted` (Bool). Changes on one device SHALL propagate to the user's other devices subject to the same offline behavior as save sync.

#### Scenario: Volume change syncs to another device

- **WHEN** the user lowers the music volume on iPad to 0.2 and brings their Mac online
- **THEN** within one sync cycle, the Mac's music volume reads 0.2

#### Scenario: Offline volume change is queued

- **WHEN** the user changes a volume setting while offline
- **THEN** the change is persisted locally and queued for upload at the next sync opportunity

### Requirement: AudioCoordinator consumes per-tick events

`CityAudio` SHALL expose an `AudioCoordinator` type that accepts the `[WorldEvent]` of the ticks one timer firing ran and routes each event through the bindings table to the engine. The coordinator MUST be the only public entry point the app shells use to dispatch audio. It MUST be safe to call from the main actor.

#### Scenario: Coordinator dispatches every event

- **WHEN** the app shell calls `coordinator.consume(events: result.events)` with three events
- **THEN** the coordinator looks up bindings for each of the three events in declared order

#### Scenario: Coordinator is main-actor safe

- **WHEN** `AudioCoordinator` methods are inspected via the Swift concurrency model
- **THEN** every public method is callable from `@MainActor` contexts without compiler warnings

### Requirement: Manifest and bindings ship from project repository

Both `Resources/Audio/manifest.json` and `Resources/Audio/bindings.json` SHALL be hand-authored, version-controlled files. The audio layer MUST NOT generate either at build time. CI MUST verify both files parse and that bindings reference only files present in the manifest.

#### Scenario: Bindings reference manifest paths

- **WHEN** `scripts/check-audio-manifest.sh` runs
- **THEN** every `file` value in `bindings.json` matches a `path` value in `manifest.json`, and the script exits 0

#### Scenario: Orphan bindings fail CI

- **WHEN** a binding references a file not listed in the manifest
- **THEN** the check exits non-zero and names the offending binding entry

### Requirement: Environment node on the loop bus

The audio engine graph SHALL insert an `AVAudioEnvironmentNode` between the `loop` mixer and the engine's main mixer when `AudioSettings.spatialAudioEnabled` is true. The `music`, `sfx`, and `ambient` buses MUST connect to the main mixer directly without passing through the environment node.

#### Scenario: Loop bus routes through the environment node

- **WHEN** `AudioEngine` is initialized with `spatialAudioEnabled = true`
- **THEN** the loop mixer's output node is the `AVAudioEnvironmentNode` and the environment node connects to the main mixer

#### Scenario: Music bus bypasses the environment node

- **WHEN** the same engine is inspected
- **THEN** the music, sfx, and ambient mixers connect directly to the main mixer without an intermediate environment node

#### Scenario: Bypass toggle removes the environment node

- **WHEN** `AudioEngine.setSpatialEnabled(false)` is called
- **THEN** the loop bus is reconnected directly to the main mixer and no environment node is in the loop chain

### Requirement: Cue dispatched with optional position

The `AudioCoordinator.CueDispatcher` typealias SHALL be `(DispatchedCue) -> Void` where `DispatchedCue` carries both the `Bindings.Cue` and an optional `TileCoordinate` derived from the event's primary entity. Coordinator resolution MUST use the most recent `WorldSnapshot` passed to `consumeSnapshot(_:)`; events fired before any snapshot is consumed receive `position: nil`.

#### Scenario: Loop cue carries the entity's position

- **WHEN** a `productionResumed` event fires for entity E whose `buildings[E].anchor` is `(5, 7)` and the bindings has a loop cue for that event
- **THEN** the dispatched cue's `position` is `TileCoordinate(x: 5, y: 7)`

#### Scenario: Non-entity events have nil position

- **WHEN** a `taxesCollected` event fires
- **THEN** the dispatched cue's `position` is nil

#### Scenario: Coordinator falls back to nil before any snapshot has been consumed

- **WHEN** an event with an `EntityID` is dispatched before `consumeSnapshot(_:)` is ever called
- **THEN** the dispatched cue's `position` is nil

### Requirement: Spatialized loop playback

When the environment node is in the graph and a loop cue has a non-nil position, the `EngineCuePlayer` SHALL set the player node's `position` (an `AVAudio3DPoint` with `x = tile.x`, `y = 0`, `z = tile.y`) so the listener perceives distance and pan. Cues with `spatialize == false`, or with `bus != .loop`, MUST NOT be spatialized.

#### Scenario: Spatialized loop applies the cue position to the player

- **WHEN** a loop cue at position `(8, 3)` is dispatched with spatial audio enabled
- **THEN** the corresponding `AVAudio3DMixing.position` reads `(8, 0, 3)`

#### Scenario: Unspatialized cue ignores position

- **WHEN** a cue with `spatialize: false` is dispatched at position `(8, 3)`
- **THEN** the player is not connected through the environment node and its position is not applied

#### Scenario: Cue defaults to spatialized on the loop bus

- **WHEN** a loop-bus cue has no `spatialize` field in JSON
- **THEN** it is treated as spatialized

### Requirement: Listener position from camera

`AudioStack.setListenerPosition(_:)` SHALL write the supplied tile coordinate to the environment node's listener position. The renderer SHALL push a new listener position at most once per wall-clock second; sub-tile camera oscillations between updates MUST NOT reach the audio engine. When spatial audio is disabled, `setListenerPosition` MUST be a no-op.

#### Scenario: Camera-center tile is exposed

- **WHEN** the camera's `centerTile()` is invoked with a camera at world center `(8.4, 6.2)`
- **THEN** it returns `TileCoordinate(x: 8, y: 6)` (floor semantics, defined in the `rendering-2_5d` spec)

#### Scenario: Listener push throttled to 1 Hz

- **WHEN** the renderer's per-frame tick fires 120 times within one second (ProMotion)
- **THEN** `setListenerPosition` writes to the environment node at most once across that window

#### Scenario: Listener position writes to environment node

- **WHEN** `AudioStack.setListenerPosition(TileCoordinate(x: 4, y: 5))` is called and spatial audio is enabled
- **THEN** the environment node's `listenerPosition` reads `(4, 0, 5)`

### Requirement: Spatial audio settings

`AudioSettings` SHALL persist three new keys:

- `audio.spatialEnabled: Bool` (default true)
- `audio.spatialReferenceDistance: Float` (default 4.0 — tiles within this distance play at full volume)
- `audio.spatialMaxDistance: Float` (default 32.0 — sources beyond this distance are inaudible)

These keys SHALL participate in `AudioSettingsSync` cross-device sync. Changing the toggle MUST rebuild the engine's loop chain accordingly; changing the distance values MUST update the environment node's `distanceAttenuationParameters` in place without rebuilding the graph.

#### Scenario: Spatial toggle persists

- **WHEN** the user disables spatial audio and relaunches the app
- **THEN** the next session starts with `spatialAudioEnabled = false` and the engine graph reflects the bypass

#### Scenario: Spatial toggle synced to other device

- **WHEN** the user disables spatial audio on one device and a second device pulls cloud settings
- **THEN** the second device's `AudioSettings.spatialAudioEnabled` reads false

#### Scenario: Default settings enable spatial audio

- **WHEN** a fresh install reads `AudioSettings` for the first time
- **THEN** `spatialAudioEnabled` is true, `spatialReferenceDistance` is 4.0, and `spatialMaxDistance` is 32.0

### Requirement: Ambient bed section

`Bindings` SHALL accept an optional `ambient` section listing one or more tracks. When present and non-empty, `AudioStack` MUST start the first track as a looped cue on the `ambient` bus on the first non-empty `[WorldEvent]` it consumes. Multi-track ambient sections SHALL use the same no-repeat-within-last-two shuffle policy as the `music` section.

#### Scenario: Ambient track starts on first non-empty events

- **WHEN** `AudioStack` is constructed with a bindings document containing `ambient.tracks` and `consume(events:)` is called with a non-empty array
- **THEN** the ambient track is dispatched as a loop cue on the `ambient` bus exactly once

#### Scenario: Ambient track loops indefinitely

- **WHEN** the ambient cue's file reaches its end inside the engine
- **THEN** the cue is re-scheduled so playback continues without a perceptible gap

#### Scenario: Empty ambient section is a no-op

- **WHEN** the bindings document has no `ambient` section, or its `tracks` array is empty
- **THEN** no ambient cue is dispatched and the `ambient` bus stays silent

### Requirement: Stop-action cues

`Bindings.Cue` SHALL accept an optional `action` field whose values are `start` (default) and `stop`. A `stop` cue MUST NOT initiate playback; it MUST instead invoke `AudioCoordinator.stopLoop(for:)` for the event's primary entity ID. A `stop` cue without an associated `EntityID` (e.g. on a non-entity event) MUST be a no-op.

#### Scenario: Stop cue halts the active loop

- **WHEN** a `productionStalled` event for entity E is dispatched and the bindings file has a `stop`-action cue for that event
- **THEN** the active loop player for entity E is stopped and removed from `activeLoops`

#### Scenario: Stop cue is a no-op without an active loop

- **WHEN** a `stop`-action cue fires for an entity that has no active loop
- **THEN** no error is raised and no playback is initiated

### Requirement: Kind-filtered cues

`Bindings.Cue` SHALL accept an optional `kindFilter` of `BuildingKind`. When set, the coordinator MUST skip the cue unless the event's `kind` payload (where present) equals the filter. Events whose case does not carry a `kind` (e.g. `taxesCollected`) MUST treat a `kindFilter` as a non-match.

#### Scenario: Kind filter restricts a cue to matching events

- **WHEN** a cue bound to `productionResumed` has `kindFilter: sawmill` and the event payload's `kind` is `lumberjackHut`
- **THEN** the cue is not dispatched

#### Scenario: Kind filter matches when payload matches

- **WHEN** the same cue receives a `productionResumed` event with `kind: sawmill`
- **THEN** the cue is dispatched normally

### Requirement: Snapshot-driven loop teardown

`AudioCoordinator` SHALL expose a `consumeSnapshot(_ snapshot: WorldSnapshot)` method intended to be called by the app shell once per timer firing that ran a tick, before `consume(events:)`. The method MUST iterate `activeLoops` and call `stopLoop(for:)` for every entity ID not present in `snapshot.buildings`. The method MUST be idempotent and safe to call from `@MainActor` contexts.

#### Scenario: Snapshot diff stops loops for missing entities

- **WHEN** a sawmill with an active loop is demolished and the next post-tick snapshot no longer contains its entity ID
- **THEN** `consumeSnapshot(_:)` halts the loop player and removes the entry from `activeLoops`

#### Scenario: Snapshot consume is a no-op for unchanged worlds

- **WHEN** `consumeSnapshot(_:)` is called with a snapshot whose `buildings` map contains every currently-looping entity
- **THEN** no `stopLoop` calls fire and no audio state changes

### Requirement: No loop for a removed building

`consume(events:)` MUST NOT start a loop for an entity that the last snapshot lacks. That snapshot is the state after the firing's last tick, while the events are those of all its ticks, so nothing would stop the loop until the next ticked firing. Before the first snapshot, loops start as bound. One-shot cues are not affected.

#### Scenario: No loop starts for a building the snapshot lacks

- **WHEN** `consume(events:)` receives a loop-start event for an entity that the last snapshot's `buildings` does not contain
- **THEN** no cue is dispatched and no loop is registered

#### Scenario: A removed building's own sound still plays

- **WHEN** `consume(events:)` receives `buildingDemolished` or `buildingBurntDown` for an entity that the last snapshot's `buildings` does not contain
- **THEN** the one-shot cue is dispatched

### Requirement: Music ducking

When `AudioSettings.musicDucksUnderSFX` is true, a cue on the `sfx` bus whose event the bindings' `duckingEvents` names SHALL cause the `music` mixer's `outputVolume` to ramp down to half its current value over ~30 ms and recover to the configured level over ~300 ms. Loop and ambient cues MUST NOT trigger ducking. Overlapping SFX cues MUST extend the release window rather than stack reductions. Frequent sounds (carriers, placements, finished work, taxes, market trades and interface sounds) MUST NOT be in `duckingEvents`. Ducking SHALL be a gain on top of the set music volume, so a volume set during a duck holds. Bindings without `duckingEvents` duck for every `sfx` cue.

#### Scenario: SFX cue ducks the music bus

- **WHEN** an important SFX cue is dispatched and the music bus's `outputVolume` is V
- **THEN** within one audio render cycle the music bus reads `V * 0.5`

#### Scenario: Frequent sounds leave the music alone

- **WHEN** a carrier, placement, tax or interface sound is dispatched
- **THEN** the music bus is not lowered

#### Scenario: A slider moved during a duck keeps its value

- **WHEN** the music volume is set while the music is ducked
- **THEN** the bus plays at half the new value, then at the new value

#### Scenario: Music recovers after release window

- **WHEN** ~330 ms have elapsed since the most recent SFX cue
- **THEN** the music bus's `outputVolume` reads V again

#### Scenario: Loop and ambient cues do not duck music

- **WHEN** a loop-start or ambient cue is dispatched
- **THEN** the music bus's `outputVolume` is unchanged

#### Scenario: Ducking respects the user toggle

- **WHEN** `AudioSettings.musicDucksUnderSFX` is false and an SFX cue is dispatched
- **THEN** the music bus volume is unchanged

### Requirement: Carrier arrival cue

The shipped Phase 2 bindings SHALL bind `carrierArrived` to a one-shot cue on the `sfx` bus. The audio engine does not need to know the carrier's good or amount — a single cue is dispatched per arrival event regardless of payload.

#### Scenario: Carrier arrival plays a one-shot

- **WHEN** a `carrierArrived` event is dispatched and the Phase 2 bindings are loaded
- **THEN** exactly one cue is dispatched on the `sfx` bus per arrival event

### Requirement: Ambient beds follow season and shore

When the bindings' `ambient` section names a bed per season (`seasons`) and a `coast` bed, the ambience SHALL follow the game's context:

- **Season.** The current season's bed SHALL have a target gain of 1 minus half the sea share. The other seasons' beds SHALL target 0.
- **Shore.** The sea share is the fraction of tiles within 6 tiles of the listener that are water. The coastal bed SHALL target the sea share times 1.5, at most 1.
- **Glide.** Every gain SHALL move toward its target by at most 0.25 per second of wall-clock time, so a full crossfade takes 4 seconds. The audio layer SHALL drive the glide from its own 10 Hz timer, so the pace is the same at every game speed and while the game is paused.
- **Start and stop.** A bed SHALL start silent when its target first rises above 0, and stop once its gain has fallen back to 0.
- **No snapshot yet.** Until the first snapshot arrives, the ambience SHALL stay silent.
- **Session end.** When the game session ends, every bed SHALL stop and the scene SHALL forget the season, sea share, listener and snapshot. This overrides, for seasonal beds, the earlier rule that the ambient bed keeps playing at session end.
- **No listener.** With no listener, the sea share SHALL be 0.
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
- **WHEN** the listener moves to a tile where half the surrounding tiles are water, in summer
- **THEN** the coastal bed targets 0.75 and the summer bed 0.75

#### Scenario: Ambience waits for the world
- **WHEN** time passes before any snapshot arrives
- **THEN** no bed starts

### Requirement: Game events have sounds

The shipped bindings SHALL bind each of these events to at least one one-shot cue on the `sfx` bus: `buildingDemolished`, `placementRejected`, `bankruptcyWarning`, `bankruptcyResolved`, `seasonChanged`, `historyEvent`, `ageAdvanced`, `rivalAgeAdvanced`, `scenarioWon`, `monumentCompleted`, `fuelRanOut`, `commissionStarted`, `marketTraded`, `tradeCompleted`, `caravanSold`, `buildingCaughtFire`, `fireExtinguished` and `buildingBurntDown`. Every bound file SHALL be generated by the project's sound generator. The three trade events SHALL share a set of at least three coin sounds, one picked at random per trade. `rivalAgeAdvanced` SHALL play the age peal more quietly than `ageAdvanced`.

A road tile SHALL play the placement sound only: the `constructionCompleted` cues exclude roads (`excludeKind`). A rival town's own events SHALL play nothing: those of a rival's building, and carriers arriving on a rival's island. Trades and orders that involve the player still play, as does `rivalAgeAdvanced`.

#### Scenario: A road plays the placement sound only
- **WHEN** a road tile is placed and completes
- **THEN** one sound plays, the placement sound

#### Scenario: Rival towns are silent
- **WHEN** events come from a rival's buildings and island
- **THEN** nothing plays, while the same events from the player's town do, and trades and orders still play

#### Scenario: Every listed event has a sound
- **WHEN** the shipped bindings are loaded
- **THEN** each listed event has a start cue on the `sfx` bus whose file the generator's manifest entries name

#### Scenario: Trades pick among coin sounds
- **WHEN** the shipped bindings are loaded
- **THEN** `marketTraded`, `tradeCompleted` and `caravanSold` each have the same three or more coin cues

#### Scenario: A rival's new age sounds farther away
- **WHEN** the shipped bindings are loaded
- **THEN** `rivalAgeAdvanced` plays the same file as `ageAdvanced` at a lower volume

### Requirement: Interface sounds are bound by name

`AudioStack.playInterfaceSound(_ name:)` SHALL play a cue bound to the key `ui.<name>` in `bindings.json` as a one-shot. A name without a binding SHALL play nothing. The shipped bindings SHALL bind `ui.tap`, `ui.select`, `ui.toggle`, `ui.open`, `ui.close` and `ui.reject` to generated sounds on the `sfx` bus.

#### Scenario: Interface sounds are bound
- **WHEN** the shipped bindings are loaded
- **THEN** each of `ui.tap`, `ui.select`, `ui.toggle`, `ui.open`, `ui.close` and `ui.reject` has a start cue on the `sfx` bus whose file the generator made

#### Scenario: Interface sound lookup
- **WHEN** an interface sound named `open` is played with bindings that bind `ui.open`, and one named `missing` with no binding
- **THEN** the cue for `ui.open` is chosen, and nothing for `missing`

### Requirement: Music follows the title screen, the game and the season

A `MusicDirector`, ticked by wall-clock time, SHALL choose the music:

- **On the title screen.** The `music.title` track SHALL play and start again each time it ends. Without a title track, the title SHALL use the in-game choice.
- **In a game.**
  - Each track SHALL play once.
  - The director SHALL then wait `gapSecondsBetweenTracks` (default 30) and start the next track.
  - It SHALL pick the next track with the no-repeat-within-last-two shuffle, among the tracks whose `seasons` include the current season or that have no `seasons`. If no track fits, it SHALL pick among all tracks.
- **When the context changes** (a game starts or ends):
  - the playing track SHALL fade out over `crossfadeSeconds` (default 3);
  - the new context's track SHALL fade in over the same time, at once, with no gap.
- **When the game is lost** (`gameOver`), the playing track SHALL fade out at once, and no track SHALL start until the game-over sound has finished.
- **With no music bound,** nothing SHALL play.

#### Scenario: The title theme plays on the menu
- **WHEN** the app starts with a title track bound
- **THEN** the title track starts, and starts again when it ends

#### Scenario: The music waits out the game-over bells
- **WHEN** the game is lost while a track plays
- **THEN** the track fades out, and the next starts only after the bells have finished

#### Scenario: Starting a game crossfades to game music
- **WHEN** a game starts while the title theme plays
- **THEN** the title theme fades out over 3 seconds while a game track fades in

#### Scenario: Game tracks are separated by the gap
- **WHEN** a 60-second game track ends
- **THEN** nothing new starts for 30 seconds, and then the next track starts

#### Scenario: The season leans the choice
- **WHEN** it is winter and one track is tagged winter, one summer and one untagged
- **THEN** the summer track is never chosen

#### Scenario: Returning to the title brings back its theme
- **WHEN** the game ends while a game track plays
- **THEN** the game track fades out and the title theme fades in

### Requirement: Procedural sounds are generated in the repository

Every sound the project authors itself SHALL come from a recipe in `scripts/audio/`, rendered by `make audio` into a mono IMA4 `.caf` file under `Resources/Audio/`. Rendering MUST be deterministic: on any machine, the same recipes SHALL produce byte-identical files, so the generator MUST NOT depend on platform maths libraries or unseeded randomness. Each rendered sound SHALL be normalised to its bus's level: one-shots on the `sfx` bus by the RMS of their loudest 50 ms, and `loop` and `ambient` sounds by their overall RMS. No sample MAY exceed 0.95 of full scale. A generated sound's manifest entry SHALL name the generator as its author and source, under the CC0 license.

#### Scenario: Regenerating reproduces the committed sounds
- **WHEN** `make audio-check` renders every recipe
- **THEN** each result is byte-identical to the committed file, and the check exits 0

#### Scenario: A stale sound fails the check
- **WHEN** a recipe changes and its committed file is not regenerated
- **THEN** `make audio-check` names that file and exits non-zero

#### Scenario: Generated sounds open on Apple platforms
- **WHEN** CityAudio opens each bundled sound with `AVAudioFile`
- **THEN** every file opens with at least one frame

### Requirement: Every workshop has a work loop

The shipped bindings SHALL give every building kind that has a production recipe, except the monument, a loop cue on the `loop` bus, filtered to that kind. The cue SHALL be bound to both `productionCycleCompleted` and `productionResumed`, so a workshop's loop starts with its first finished cycle and again after a stall. `productionStalled` SHALL be bound to a stop cue for every kind.

#### Scenario: Every producing kind has a loop
- **WHEN** the shipped bindings are loaded
- **THEN** for each kind with a production recipe other than the monument, `productionCycleCompleted` and `productionResumed` each have a looping cue filtered to that kind, and `productionStalled` has a stop cue that matches it

#### Scenario: A workshop's loop starts with its first cycle
- **WHEN** a bakery that never stalled completes its first production cycle
- **THEN** the coordinator starts the bakery's loop once, and later cycles start no second loop

### Requirement: Loop players follow their buildings

The cue player SHALL keep at most one loop player per entity, so two workshops of one kind play two loops, each at its own building. When the coordinator stops an entity's loop (a stop cue, or the entity leaving the snapshot), the cue player MUST stop and detach that entity's player. At most `loopsPerSound` (2 in the shipped bindings) of them SHALL play the same file, the nearest. At most 8 loops SHALL play at once: those whose buildings are nearest the listener, nearer first, with loops that have no position after those that do. A playing loop SHALL count as 3 tiles nearer than it is, so a loop that is not playing replaces it only when clearly nearer. The choice SHALL be made again whenever a loop starts or stops and whenever the listener moves. A loop SHALL fade in when it starts and fade out before its player is released, over 0.25 seconds.

#### Scenario: Two workshops of one kind each get a loop
- **WHEN** loops start for sawmills E1 and E2
- **THEN** both are chosen to play, keyed by E1 and E2

#### Scenario: A stop reaches the cue player
- **WHEN** the coordinator stops the loop of entity E
- **THEN** its stop handler is called with E

#### Scenario: A stopped loop's player is released
- **WHEN** entity E's loop starts twice, is stopped, and starts again
- **THEN** one voice played, was stopped and released, and the restart made a new voice

#### Scenario: Moving the listener re-chooses the loops
- **WHEN** ten loops play near tile (0, 0) and the listener moves to (20, 0)
- **THEN** the nearest loop to the old spot stops and the farthest starts

#### Scenario: A demolished workshop's loop stops
- **WHEN** a sawmill's loop plays and the next snapshot no longer holds the sawmill
- **THEN** its voice is stopped and released

#### Scenario: A playing loop holds its place near the boundary
- **WHEN** a playing loop is 10 tiles away and one that is not playing is 9 tiles away, with room for one loop
- **THEN** the playing loop keeps playing, and only when it is 14 tiles away does the nearer one replace it

#### Scenario: At most two of one workshop loop
- **WHEN** four sawmills and one mill want to play
- **THEN** the two nearest sawmills and the mill are chosen

#### Scenario: Only the nearest loops play
- **WHEN** ten loops want to play, at distances 1 through 10 tiles from the listener
- **THEN** the 8 nearest are chosen, and when the listener moves next to the farthest, it is chosen instead of the one now farthest away

### Requirement: Stop cues need no bus

A cue whose `action` is `stop` plays nothing, so it MAY leave out `bus`. Every other cue MUST name its bus. The shipped bindings MUST decode; a document that fails to decode silences every cue.

#### Scenario: Shipped bindings decode with bus-less stop cues
- **WHEN** the shipped `bindings.json`, whose `productionStalled` stop cues have no `bus`, is loaded against the shipped manifest
- **THEN** it decodes, and its stop cues have the `stop` action

#### Scenario: A start cue without a bus is rejected
- **WHEN** a start cue in a bindings document leaves out `bus`
- **THEN** decoding fails

### Requirement: A session's loops end with it

When the player leaves a game (Quit to Title, or a new game or load replacing it), the title screen SHALL end the game session, and the app shell SHALL then stop every building loop through `AudioStack.endSession()`. The coordinator SHALL forget its active loops and cached snapshot, so a new game that reuses entity IDs starts its loops afresh. Music and the ambient bed SHALL keep playing.

#### Scenario: A session's loops end with it
- **WHEN** a sawmill's loop plays and the session ends
- **THEN** its voice is stopped, and in the next game a sawmill with the same entity ID starts a new loop

#### Scenario: Returning to the title ends the session
- **WHEN** the player returns to the title from a game
- **THEN** the game session's end handler runs exactly once

### Requirement: A broken audio document is reported

When the bundle holds `manifest.json` or `bindings.json` but the file fails to load, `AudioBundleLoader` SHALL report the error, as a fault in the system log by default, and then fall back to an empty document. A missing file SHALL fall back silently, as before.

#### Scenario: A broken bindings file is reported
- **WHEN** the bundle's `bindings.json` has a start cue without a bus
- **THEN** the loader reports one error naming `bindings.json` and returns empty bindings

### Requirement: Music keeps real time and loops its title theme

The audio layer SHALL advance the music director and the ambient scene by the wall-clock time measured between timer firings, and the timer SHALL fire in the common run-loop modes, so menus and scrolling don't stall the music. The title theme SHALL play as a looping voice that the director starts once. Returning to the title SHALL clear the director's season. A track that fails to play (its file won't load, or the engine won't start) MUST NOT count as playing: the director SHALL try again on the next tick, with the fade it was asked for.

#### Scenario: The title theme loops without a restart
- **WHEN** a 20-second title theme has played for a minute
- **THEN** the director has started it exactly once, as a loop

#### Scenario: Game, title and game again
- **WHEN** a game starts, the player returns to the title, and another game starts
- **THEN** each change fades the playing track out and the next one in, and the title theme starts as a loop each time

#### Scenario: A new game starts without the last game's season
- **WHEN** a winter game ends and the title returns
- **THEN** the director has no season until the next game's first snapshot

#### Scenario: A track that fails to play is tried again
- **WHEN** a game track fails to play
- **THEN** the director does not wait out its length, and tries again on the next tick with the same fade

### Requirement: One-shots don't cut off long sounds

A one-shot SHALL play on the next node of its bus's pool, in rotation, that is not still playing. When every node is still playing, it SHALL take the node that finishes soonest among those playing a cue of 1.5 seconds or less, and only when every node plays a longer cue SHALL it take the one that finishes soonest.

#### Scenario: A free node is used
- **WHEN** node 0 is still playing and node 1 is free, and the rotation is at node 0
- **THEN** the one-shot plays on node 1

#### Scenario: A long peal is not cut off
- **WHEN** every node is busy, node 0 with a 4-second peal ending in 3 seconds and nodes 1–3 with short clinks ending later than that
- **THEN** the one-shot takes the short clink that ends soonest, and the peal plays on

### Requirement: Every bound key is a real event

Every key in the shipped `bindings.json` SHALL either name a `WorldEvent` case as `AudioCoordinator` reports it, or start with `ui.` for an interface sound.

#### Scenario: Bound keys are event names
- **WHEN** the shipped bindings are loaded
- **THEN** each key is a case key the coordinator produces for some event, or an interface sound name

### Requirement: Identical one-shots are rate-limited

A one-shot's cue is the binding key it was dispatched for: the event's case name, or `ui.<name>` for an interface sound. A one-shot dispatched without a key is its file. The cue player SHALL NOT start a one-shot whose cue started less than 50 ms earlier, or has already started 6 times in the last second. The bindings' `oneShotGaps` MAY set a longer gap per event: the shipped bindings set 1.2 s for `carrierArrived`, so carriers sound under 60 times a minute, and 0.25 s for `buildingPlaced`, so a swiped road is not a machine gun. A one-shot held back this way SHALL be dropped, not deferred. Each cue is limited on its own, so the files bound to one event share a limit, and two events bound to the same file don't hold each other back. Loops, music and ambient beds MUST NOT be limited. The coordinator still dispatches one cue per event; the limit applies where the cue player starts it.

#### Scenario: A burst in one frame plays once

- **WHEN** 100 cues for the same one-shot file are dispatched in one frame
- **THEN** the file starts once

#### Scenario: Spaced cues all play

- **WHEN** the same one-shot is dispatched every 200 ms for one second
- **THEN** every one of them starts

#### Scenario: At most six a second

- **WHEN** the same one-shot is dispatched every 60 ms for one second
- **THEN** 6 of them start

#### Scenario: Carriers sound under sixty times a minute

- **WHEN** a carrier arrives every 100 ms for a minute
- **THEN** fewer than 60 carrier sounds start

#### Scenario: A gap longer than the counting window holds

- **WHEN** a cue with a 1.5 s gap is asked for 1.2 s after it started
- **THEN** it does not start

#### Scenario: A swiped road is not a machine gun

- **WHEN** a placement is dispatched every 50 ms for two seconds
- **THEN** at most 8 placement sounds start

#### Scenario: Different cues don't hold each other back

- **WHEN** one file is dispatched in the same frame for two different events (`ageAdvanced` and `rivalAgeAdvanced` share a peal)
- **THEN** both start

#### Scenario: Takes of one event share a limit

- **WHEN** two of the files bound to one event are dispatched in the same frame
- **THEN** one of them starts

### Requirement: One-shot starts never back up

A pool node already running in the engine's current run SHALL take its next one-shot without being stopped and started again: after its last cue when that has ended, cutting it off when not. Only a node not running in the current run is started. The cue player SHALL drop a one-shot while the same cue still waits on the node queue; different cues are never dropped for waiting. A one-shot queued before the engine stopped or started again SHALL be dropped when its turn comes, not played in the new run.

#### Scenario: A busy node is not restarted

- **WHEN** a one-shot goes to a node that runs in the current run and still plays an earlier cue
- **THEN** the node takes the new cue, cutting off the earlier one, without a stop or a start

#### Scenario: A burst restarts each node at most once

- **WHEN** 100 different one-shot files are dispatched in one frame to a bus of 4 nodes while the node queue is held
- **THEN** every one of them is scheduled, and the node queue starts a node at most 4 times

#### Scenario: A waiting cue holds back the same cue

- **WHEN** the same cue is dispatched three times while the node queue is held
- **THEN** it plays once

#### Scenario: A restart drops cues queued before it

- **WHEN** a one-shot waits on the node queue and the engine is stopped and started again before its turn
- **THEN** the one-shot is dropped and no node is started for it

### Requirement: Voice start and stop are idempotent

A voice (a building loop or a music track) SHALL schedule its file and start its node only on its first start, and SHALL fade out, stop and detach its node only on its first stop. A voice that has stopped MUST NOT start again.

#### Scenario: A second start does nothing

- **WHEN** a looping voice is started twice
- **THEN** its file is scheduled twice, as for one start, and its node is started once

#### Scenario: A second stop does nothing

- **WHEN** a voice is stopped twice
- **THEN** its node is stopped and detached once

### Requirement: One-shots play in one format

Every one-shot asset SHALL be mono or stereo, at any sample rate. The cue player SHALL convert each one-shot, when it first loads it, to the pool's format: 44.1 kHz stereo, a mono asset playing from both channels. Every pool node is connected in that format, so cues of different source formats can share a node. A test SHALL load every one-shot in the shipped bindings and fail on one that doesn't convert.

#### Scenario: Different formats share a node

- **WHEN** a mono 44.1 kHz one-shot plays on a pool node and a stereo 48 kHz one-shot plays next on the same node
- **THEN** both are scheduled on the running node, and nothing traps

#### Scenario: A shipped one-shot in an unexpected format is caught

- **WHEN** a one-shot in the shipped bindings has more than two channels or doesn't read
- **THEN** the shipped-asset test fails, naming the file

### Requirement: Original music is composed and rendered in the repository

The game's original music SHALL be written as text scores in `scripts/audio/music/` and rendered by its offline synthesizer into mono IMA4 files under `Resources/Audio/music/`, using no recorded samples. Rendering MUST be deterministic: the same scores SHALL produce byte-identical files on every machine, so `make music-check` can compare them.

The shipped bindings SHALL:
- bind a title theme;
- give every season at least one game track whose tags include it or that has none.

Each original piece SHALL have a manifest entry by "Citybuilder original score", under CC0, whose title marks it as original and generated in the repository.

#### Scenario: Regenerating reproduces the committed music
- **WHEN** `make music-check` renders every score
- **THEN** each result is byte-identical to the committed file, and the check exits 0

#### Scenario: Music covers the menu and every season
- **WHEN** the shipped bindings are loaded
- **THEN** a title theme is bound, and each season has a game track that suits it

#### Scenario: Original music is credited
- **WHEN** the shipped manifest is loaded
- **THEN** every file under `music/` other than `bards-tale.m4a` has an entry by "Citybuilder original score" whose title says it is original and generated in-repo
