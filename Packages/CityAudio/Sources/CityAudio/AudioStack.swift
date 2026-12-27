import AVFoundation
import CityCore
import CityPersistence
import Foundation

/// Top-level wiring of the audio layer. App shells construct one of these
/// at launch and pass `consume(events:)` into `GameSession`. The stack
/// orchestrates:
///
/// - `AudioEngine` — AVAudioEngine wrapper with four mixer buses.
/// - `AudioSettings` — persisted volumes + mute, observable.
/// - `PlatformAudioSession` — iOS audio-session category + interruption.
/// - `Manifest` + `Bindings` — loaded from the resource bundle.
/// - `EngineCuePlayer` — real cue dispatcher backed by AVAudioPlayerNode.
/// - `AudioCoordinator` — routes per-tick `[WorldEvent]` through bindings.
///
/// Per design D12 (single integration point): app shells only need to
/// touch `AudioStack`; everything else is internal wiring.
@MainActor
public final class AudioStack {
    public let engine: AudioEngine
    public let settings: AudioSettings
    public let session: PlatformAudioSession
    public let manifest: Manifest
    public let bindings: Bindings
    public let player: EngineCuePlayer
    public let coordinator: AudioCoordinator
    public let music: MusicDirector
    public let ambientBed: AmbientBed
    /// Seasonal and coastal beds, when the bindings name them.
    public let ambientScene: AmbientScene?
    let ships: ShipSounds
    /// Optional iCloud sync layer. Non-nil when the app shell passes a
    /// `CloudKeyValueStore` (typically `UbiquitousAudioSettingsStore` in
    /// production). The settings model writes through to UserDefaults
    /// either way — the sync layer only mirrors to iCloud.
    public let settingsSync: AudioSettingsSync?
    private var clock: Timer?
    private var lastTick = ContinuousClock.now
    private var pulse = SimulationPulse()
    /// The latest snapshot the ships haven't been read from: they wait for its events, so an alarm
    /// of the same tick holds them back.
    private var unreadSnapshot: WorldSnapshot?

    public init(
        bundle: Bundle = .main,
        userDefaults: UserDefaults = .standard,
        cloudStore: CloudKeyValueStore? = nil
    ) {
        let manifest = AudioBundleLoader.loadManifest(in: bundle)
        let bindings = AudioBundleLoader.loadBindings(manifest: manifest, in: bundle)
        // iOS pre-configures the AVAudioSession before AVAudioEngine() so the
        // engine's session association at construction finds a valid session
        // rather than logging -10879 and entering a degraded state. macOS
        // no-op. The PlatformAudioSession instance below still does its own
        // activate() to install the interruption observer.
        PlatformAudioSession.configureSessionEarly()
        let settings = AudioSettings(userDefaults: userDefaults)
        let engine = AudioEngine(spatialEnabled: settings.spatialAudioEnabled)
        // Apply persisted distance attenuation (no-op when spatial is off).
        engine.setSpatialDistances(
            reference: settings.spatialReferenceDistance,
            max: settings.spatialMaxDistance
        )
        let session = PlatformAudioSession(engine: engine)
        let player = EngineCuePlayer(
            engine: engine, bundle: bundle,
            oneShotGaps: bindings.oneShotGaps ?? [:], loopsPerSound: bindings.loopsPerSound
        )

        Self.applyVolumes(settings, to: engine)
        settings.onMixChange = { [weak settings, weak engine] in
            guard let settings, let engine else { return }
            Self.applyVolumes(settings, to: engine)
        }

        let ships = Self.shipSounds(bindings: bindings, player: player)
        let dispatcher = Self.alarming(
            ships, bindings: bindings, player: player,
            then: Self.dispatcher(settings: settings, bindings: bindings, engine: engine, player: player)
        )
        let coordinator = AudioCoordinator(bindings: bindings, dispatch: dispatcher) { [weak player] entity in
            player?.stopLoop(entity: entity)
        }

        let music = MusicDirector(
            section: bindings.music,
            play: { [weak player] path, fade, loops in player?.playMusic(path, fade: fade, loops: loops) ?? false },
            fadeOut: { [weak player] path, fade in player?.fadeOutMusic(path, fade: fade) },
            duration: { [weak player] path in player?.duration(of: path) }
        )
        let ambientBed = AmbientBed(section: bindings.ambient) { [weak player] dispatched in
            player?.play(dispatched)
        }

        self.manifest = manifest
        self.bindings = bindings
        self.engine = engine
        self.settings = settings
        self.session = session
        self.player = player
        self.coordinator = coordinator
        self.music = music
        self.ambientBed = ambientBed
        self.ambientScene = AmbientScene(section: bindings.ambient, player: player)
        self.ships = ships
        self.settingsSync = cloudStore.map { AudioSettingsSync(store: $0, defaults: userDefaults) }
        // Pull any cloud-stored values into UserDefaults at launch so the
        // engine starts with the latest cross-device volumes.
        if let sync = settingsSync {
            Task {
                await sync.pullCloudToLocal()
                Self.applyVolumes(settings, to: engine)
            }
        }
        // Attach the interruption observer (and re-confirm session category
        // on iOS — idempotent). configureSessionEarly() above already did
        // the heavy lifting; this just brings PlatformAudioSession's
        // bookkeeping in sync.
        try? session.activate()
        startClock()
    }

    /// The production dispatcher: every cue goes to the cue player, through a
    /// `MusicDucker` when ducking is enabled, so important cues briefly dip the
    /// music. The flag is read once at construction; toggling it needs a stack
    /// rebuild (intentional, the same shape as spatial audio).
    private static func dispatcher(
        settings: AudioSettings, bindings: Bindings, engine: AudioEngine, player: EngineCuePlayer
    ) -> AudioCoordinator.CueDispatcher {
        let play: AudioCoordinator.CueDispatcher = { [weak player] dispatched in
            player?.play(dispatched)
        }
        guard settings.musicDucksUnderSFX else { return play }
        let ducker = MusicDucker(
            inner: play,
            // A gain on top of the set volume, so a slider moved mid-duck keeps its value.
            readMusicVolume: { 1 },
            writeMusicVolume: { [weak engine] value in
                engine?.musicGain = value
            },
            ducks: bindings.ducksMusic(for:)
        )
        return { dispatched in ducker.dispatch(dispatched) }
    }

    /// The ship sounds, playing through `player`.
    private static func shipSounds(bindings: Bindings, player: EngineCuePlayer) -> ShipSounds {
        ShipSounds(
            cues: bindings.bindings,
            output: ShipSounds.Output(
                play: { [weak player] cue, volume in
                    guard let player, let seconds = player.duration(of: cue.file),
                          let voice = player.voice(for: cue.file, on: cue.bus, volume: volume, loops: false)
                    else { return nil }
                    return (voice, seconds)
                },
                startWater: { [weak player] cue in
                    let silent = Bindings.Cue(file: cue.file, bus: cue.bus, volume: 0, loop: true, spatialize: false)
                    player?.play(DispatchedCue(cue: silent))
                },
                setWaterGain: { [weak player] path, gain in player?.setLoopVolume(path: path, volume: gain) },
                stopWater: { [weak player] path in player?.stopLoop(path: path) }
            ),
            now: { ProcessInfo.processInfo.systemUptime }
        )
    }

    /// `play`, with the ship sounds told of every cue important enough to duck the music.
    private static func alarming(
        _ ships: ShipSounds, bindings: Bindings, player: EngineCuePlayer,
        then play: @escaping AudioCoordinator.CueDispatcher
    ) -> AudioCoordinator.CueDispatcher {
        { [weak ships, weak player] dispatched in
            if bindings.ducksMusic(for: dispatched), let seconds = player?.duration(of: dispatched.cue.file) {
                ships?.alarm(lasting: seconds)
            }
            play(dispatched)
        }
    }

    /// Ticks the music and the ambient crossfades by wall-clock time,
    /// apart from the game's speed and pause.
    private func startClock() {
        lastTick = .now
        let timer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tickClock() }
        }
        // Common modes keep it firing while the player scrolls or holds a menu open.
        RunLoop.main.add(timer, forMode: .common)
        clock = timer
    }

    /// Advances the music and ambience by the time that really passed: a
    /// timer firing late, under load, must not slow them down.
    private func tickClock() {
        let now = ContinuousClock.now
        let elapsed = now - lastTick
        lastTick = now
        let dt = Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) * 1e-18
        music.tick(dt: dt)
        ambientScene?.tick(dt: dt)
        pulse.pass(dt)
        player.holdBuildingLoops(pulse.isStill)
        ships.tick(dt: dt, still: pulse.isStill)
    }

    /// Applies the persisted bus volumes and mute to the engine.
    private nonisolated static func applyVolumes(_ settings: AudioSettings, to engine: AudioEngine) {
        engine.setVolume(settings.musicVolume, on: .music)
        engine.setVolume(settings.sfxVolume, on: .sfx)
        engine.setVolume(settings.sfxVolume, on: .ambient)
        engine.setVolume(settings.musicVolume, on: .loop)
        engine.isMuted = settings.isMuted
    }

    /// Push the current local audio settings to the cloud store, if any.
    /// Call from the Settings UI after the user changes a slider or toggle.
    public func syncSettingsToCloud() async {
        await settingsSync?.pushLocalToCloud()
    }

    /// Forward per-tick events from `GameSession` into the coordinator.
    /// Session activation and music start happen at init now (iOS audio
    /// engine semantics require it); this just routes events.
    public func consume(events: [WorldEvent]) {
        ambientBed.consume(events: events)
        coordinator.consume(events: events)
        if let unreadSnapshot {
            ships.consume(unreadSnapshot)
            self.unreadSnapshot = nil
        }
        if events.contains(.gameOver), let bells = bindings.bindings["gameOver"]?.first?.file {
            music.hold(for: player.duration(of: bells) ?? 0)
        }
    }

    /// Plays the interface sound bound to `ui.<name>`, if any. Spec:
    /// `audio-playback` / Interface sounds are bound by name.
    public func playInterfaceSound(_ name: String) {
        guard let cue = Self.interfaceCue(name, in: bindings) else { return }
        player.play(DispatchedCue(cue: cue, event: "ui.\(name)"))
    }

    nonisolated static func interfaceCue(_ name: String, in bindings: Bindings) -> Bindings.Cue? {
        bindings.bindings["ui.\(name)"]?.filter { $0.action == .start }.randomElement()
    }

    /// Starts a game's music: the title theme crossfades to game pieces.
    /// App shells call this when a game session starts.
    public func beginSession() {
        music.setContext(.game)
    }

    /// Ends the game session's sounds: every building loop and seasonal
    /// bed stops, and the music crossfades back to the title theme. App
    /// shells call this when the player leaves a game.
    public func endSession() {
        music.setContext(.title)
        coordinator.endSession()
        player.stopAllBuildingLoops()
        ambientScene?.endSession()
        ships.endSession()
        unreadSnapshot = nil
    }

    /// Forward the per-tick `WorldSnapshot` into the coordinator so it can
    /// resolve each event's primary entity to a `TileCoordinate` for the
    /// spatial layer. Call this immediately before `consume(events:)` for
    /// the same tick. Snapshots before any events are valid — the cached
    /// snapshot is just used for entity lookups.
    public func consumeSnapshot(_ snapshot: WorldSnapshot) {
        ambientScene?.consumeSnapshot(snapshot)
        music.setSeason(snapshot.date.season)
        coordinator.consumeSnapshot(snapshot)
        pulse.beat()
        player.holdBuildingLoops(false)
        unreadSnapshot = snapshot
    }

    /// Write the listener's tile-space position to the environment node.
    /// Called by the renderer at most once per second. Also re-chooses the
    /// building loops nearest the listener. The environment node is left
    /// alone if spatial audio is disabled or `tile` is nil.
    /// Per spec `audio-playback` "Listener position from camera".
    public func setListenerPosition(_ tile: TileCoordinate?) {
        player.setListener(tile)
        ambientScene?.setListener(tile)
        ships.setListener(tile)
        guard let env = engine.environmentNode, let tile else { return }
        env.listenerPosition = AVAudio3DPoint(x: Float(tile.x), y: 0, z: Float(tile.y))
    }
}
