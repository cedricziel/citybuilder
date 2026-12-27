import AVFoundation
import CityCore
import Foundation

/// Production `AudioCoordinator.CueDispatcher` implementation. Resolves
/// the cue's file path against a `Bundle`, loads it as an `AVAudioFile`,
/// schedules playback on the appropriate bus, and (for loop cues) tracks
/// the player by source so a future `stopLoop` call can halt it.
///
/// Errors during file load or scheduling are logged and swallowed — the
/// audio layer is non-fatal by design (spec `audio-playback` "Missing
/// audio file is silent, not fatal").
@MainActor
public final class EngineCuePlayer {
    private let engine: AudioEngine
    private let bundle: Bundle
    /// Caches loaded `AVAudioFile`s by relative path so the second hit for
    /// the same cue doesn't re-read the file off disk.
    private var fileCache: [String: AVAudioFile] = [:]
    /// One-shot player nodes are pooled for reuse — we attach a small set
    /// upfront and round-robin through them.
    private var oneShotPool: [AudioBus: [AVAudioPlayerNode]] = [:]
    private var nextPoolIndex: [AudioBus: Int] = [:]
    /// When each pooled node's cue ends, so a new one-shot doesn't cut it off.
    private var poolSlots: [AudioBus: [OneShotPool.Slot]] = [:]
    /// Drives the pool nodes, off the main thread (#191).
    let oneShots: OneShotDriver
    /// One-shots read whole, so a busy pool node can take the next one without a restart (#264).
    private var bufferCache: [String: AVAudioPCMBuffer] = [:]
    /// Holds back repeats of one one-shot (#264).
    private var limiter: OneShotLimiter
    /// Loops without an entity (music, the ambient bed), keyed by path.
    private var loopPlayers: [String: AVAudioPlayerNode] = [:]
    /// Music tracks playing once, by path.
    private var musicVoices: [String: PlayerVoice] = [:]
    /// Building loops, one voice per entity, nearest the listener.
    private lazy var buildingLoops = EntityLoopMixer(
        perSound: loopsPerSound,
        arrival: { [unowned self] in arrival(fromTiles: $0) },
        makeVoice: { [unowned self] in makeVoice(for: $0, phase: $1) }
    )

    private let loopsPerSound: Int?

    public init(
        engine: AudioEngine, bundle: Bundle = .main, oneShotPoolSize: Int = 4,
        oneShotGaps: [String: TimeInterval] = [:], loopsPerSound: Int? = nil
    ) {
        limiter = OneShotLimiter(gaps: oneShotGaps)
        self.loopsPerSound = loopsPerSound
        self.engine = engine
        self.bundle = bundle
        oneShots = OneShotDriver(nodes: engine.nodes)
        for bus in AudioBus.allCases {
            var nodes: [AVAudioPlayerNode] = []
            for _ in 0 ..< oneShotPoolSize {
                let node = AVAudioPlayerNode()
                nodes.append(node)
            }
            oneShotPool[bus] = nodes
            nextPoolIndex[bus] = 0
            poolSlots[bus] = Array(repeating: OneShotPool.Slot(endsAt: 0, isLong: false), count: oneShotPoolSize)
        }
    }

    /// Dispatches a cue: loads the file, schedules it on the cue's bus,
    /// and starts playback. No-op (with a logged warning) if the file is
    /// missing or the load fails.
    public func play(_ dispatched: DispatchedCue) {
        let cue = dispatched.cue
        guard let file = loadFile(at: cue.file) else { return }

        do {
            try engine.start()
        } catch {
            return
        }

        if cue.loop == true, dispatched.entity != nil {
            buildingLoops.want(dispatched)
        } else if cue.loop == true {
            playLoop(dispatched: dispatched, file: file)
        } else {
            playOneShot(dispatched, file: file)
        }
    }

    /// Halts the loop player for `path`, if any.
    public func stopLoop(path: String) {
        guard let player = loopPlayers.removeValue(forKey: path) else { return }
        detach(player)
    }

    /// Starts `path` on the music bus, once or looping, fading in over `fade` seconds.
    /// Returns false when the file won't load or the engine won't start.
    @discardableResult
    public func playMusic(_ path: String, fade: Double, loops: Bool = false) -> Bool {
        guard let file = loadFile(at: path), (try? engine.start()) != nil else { return false }
        musicVoices.removeValue(forKey: path)?.stop(fade: 0)
        let node = AVAudioPlayerNode()
        engine.underlyingEngine.attach(node)
        engine.underlyingEngine.connect(node, to: engine.bus(.music), format: file.processingFormat)
        let voice = PlayerVoice(node: node, file: file, engine: engine, volume: 1, loops: loops)
        musicVoices[path] = voice
        voice.start(fade: fade)
        return true
    }

    /// Fades the music track `path` out over `fade` seconds and releases it.
    public func fadeOutMusic(_ path: String, fade: Double) {
        musicVoices.removeValue(forKey: path)?.stop(fade: fade)
    }

    /// The length of the bundled file at `path`, in seconds.
    public func duration(of path: String) -> Double? {
        guard let file = loadFile(at: path) else { return nil }
        return Double(file.length) / file.processingFormat.sampleRate
    }

    /// Sets the volume of the path-keyed loop for `path`, if it plays.
    public func setLoopVolume(path: String, volume: Float) {
        guard let player = loopPlayers[path], let file = loadFile(at: path) else { return }
        engine.nodes.setVolume(volume * LoopMix.trim(channels: file.processingFormat.channelCount), of: player)
    }

    /// Halts the building loop of `entity`; another wanted loop may take its place.
    public func stopLoop(entity: EntityID) {
        buildingLoops.stop(entity)
    }

    /// Silences every building loop, for the end of a game session.
    public func stopAllBuildingLoops() {
        buildingLoops.stopAll()
    }

    /// Moves the listener, so the nearest building loops play.
    public func setListener(_ tile: TileCoordinate?) {
        buildingLoops.setListener(tile)
    }

    /// How much of a building loop `tiles` away the environment node lets through.
    private func arrival(fromTiles tiles: Double) -> Double {
        guard let attenuation = engine.environmentNode?.distanceAttenuationParameters else { return 1 }
        return LoopMix.arrival(
            tiles: tiles,
            reference: Double(attenuation.referenceDistance),
            max: Double(attenuation.maximumDistance),
            rolloff: Double(attenuation.rolloffFactor)
        )
    }

    private func makeVoice(for dispatched: DispatchedCue, phase: Double) -> LoopVoice? {
        guard let file = loadFile(at: dispatched.cue.file) else { return nil }
        let node = startLoopPlayer(dispatched: dispatched, file: file)
        let channels = file.processingFormat.channelCount
        let (frames, sampleRate) = (file.length, file.processingFormat.sampleRate)
        return PlayerVoice(
            node: node, file: file, engine: engine,
            volume: (dispatched.cue.volume ?? 1) * LoopMix.trim(channels: channels),
            // The environment node leaves stereo where it is, full and centred.
            placesItself: channels > 1
        ) {
            let now = ProcessInfo.processInfo.systemUptime
            return LoopPhase.startFrame(phase: phase, uptime: now, frames: frames, sampleRate: sampleRate)
        }
    }

    private func detach(_ player: AVAudioPlayerNode) {
        // Detach so a later play() doesn't reuse a node that's mid-stop.
        engine.nodes.stopAndDetach(player, from: engine.underlyingEngine)
    }

    /// Plays a one-shot on a pooled node, unless it repeats its cue too soon or the same cue still
    /// waits on the queue. The main thread only picks the node and routes it; the node itself is
    /// driven on `oneShots`' queue.
    private func playOneShot(_ dispatched: DispatchedCue, file: AVAudioFile) {
        let cue = dispatched.cue
        let key = dispatched.event ?? cue.file
        let now = ProcessInfo.processInfo.systemUptime
        // A silent output still lets the first milliseconds of a new effect through.
        guard engine.isAudible(cue.bus),
              !oneShots.isWaiting(key),
              limiter.admits(key, at: now),
              let buffer = loadBuffer(at: cue.file, url: file.url),
              let (player, wasFree) = nextOneShotPlayer(on: cue.bus, buffer: buffer, now: now)
        else { return }
        let mixer = engine.bus(cue.bus)
        if player.engine !== mixer.engine {
            mixer.engine?.attach(player)
            mixer.engine?.connect(player, to: mixer, format: OneShotBuffer.format)
        }
        oneShots.play(buffer, key: key, on: player, volume: cue.volume, wasFree: wasFree)
    }

    /// `file` read whole in the pool's format, cached by `path`.
    private func loadBuffer(at path: String, url: URL) -> AVAudioPCMBuffer? {
        if let cached = bufferCache[path] { return cached }
        guard let buffer = OneShotBuffer.load(url) else { return nil }
        bufferCache[path] = buffer
        return buffer
    }

    /// Reads the one-shots at `paths` off the main thread, so their first cue doesn't stop to
    /// decode and convert. Spec: `audio-playback` / The placement sound is loaded ahead.
    @discardableResult
    func preload(_ paths: [String]) -> Task<Void, Never> {
        let urls = paths.compactMap { path in url(for: path).map { (path, $0) } }
        return Task { [weak self] in
            let loaded = await Task.detached(priority: .utility) {
                urls.compactMap { path, url in OneShotBuffer.load(url).map { AudioNodeQueue.Box((path, $0)) } }
            }.value
            for box in loaded {
                let (path, buffer) = box.value
                self?.bufferCache[path] = self?.bufferCache[path] ?? buffer
            }
        }
    }

    /// Whether the one-shot at `path` is read, for tests.
    func isBuffered(_ path: String) -> Bool {
        bufferCache[path] != nil
    }

    private func playLoop(dispatched: DispatchedCue, file: AVAudioFile) {
        let cue = dispatched.cue
        // Idempotent at this level too — if a loop is already playing for
        // this path, leave it alone. The coordinator also guards against
        // duplicate-start via its EntityID map.
        if loopPlayers[cue.file] != nil { return }
        let player = startLoopPlayer(dispatched: dispatched, file: file)
        loopPlayers[cue.file] = player
        // Two copies queued, so the next is waiting at the wrap.
        scheduleLooped(player: player, file: file, path: cue.file)
        scheduleLooped(player: player, file: file, path: cue.file)
        engine.nodes.play(player)
    }

    /// A new player for a loop cue, attached and routed, not yet scheduled.
    private func startLoopPlayer(dispatched: DispatchedCue, file: AVAudioFile) -> AVAudioPlayerNode {
        let player = AVAudioPlayerNode()
        // The environment node only places mono.
        let placeable = engine.environmentNode != nil && file.processingFormat.channelCount == 1
        let routing = Self.loopRouting(for: dispatched, environmentAvailable: placeable)
        let target = node(for: routing.target, dispatched: dispatched)
        engine.underlyingEngine.attach(player)
        if dispatched.isWork {
            engine.connectToWorkBeds(player, format: file.processingFormat)
        } else {
            engine.underlyingEngine.connect(player, to: target, format: file.processingFormat)
        }
        if let position = routing.position {
            player.position = position
        }
        player.volume = (dispatched.cue.volume ?? 1) * LoopMix.trim(channels: file.processingFormat.channelCount)
        return player
    }

    /// Where a loop cue should attach. `loopMixer` is the historical path
    /// (no 3D); `environmentNode` is the spatial path used when the cue
    /// opts in AND the engine has the environment node active.
    enum LoopRoutingTarget: Equatable {
        case loopMixer
        case environmentNode
    }

    struct LoopRouting: Equatable {
        let target: LoopRoutingTarget
        let position: AVAudio3DPoint?

        static func == (lhs: LoopRouting, rhs: LoopRouting) -> Bool {
            guard lhs.target == rhs.target else { return false }
            switch (lhs.position, rhs.position) {
            case (nil, nil): return true
            case let (lhsPos?, rhsPos?):
                return lhsPos.x == rhsPos.x && lhsPos.y == rhsPos.y && lhsPos.z == rhsPos.z
            default: return false
            }
        }
    }

    /// Pure routing decision for a loop cue. Exposed for testing.
    nonisolated static func loopRouting(
        for dispatched: DispatchedCue,
        environmentAvailable: Bool
    ) -> LoopRouting {
        // Spatial routing requires the cue to opt in (default: loop bus)
        // and the engine to have the environment node wired. Both must
        // hold; otherwise fall back to the loop mixer.
        let spatial = dispatched.isSpatialized && environmentAvailable
        guard spatial else {
            return LoopRouting(target: .loopMixer, position: nil)
        }
        if let tile = dispatched.position {
            return LoopRouting(
                target: .environmentNode,
                position: AVAudio3DPoint(x: Float(tile.x), y: 0, z: Float(tile.y))
            )
        }
        // Spatial routing was requested but no position was resolved —
        // fall back to the loop mixer; the env node would just see the
        // source at origin which is misleading.
        return LoopRouting(target: .loopMixer, position: nil)
    }

    private func node(for target: LoopRoutingTarget, dispatched: DispatchedCue) -> AVAudioNode {
        switch target {
        case .loopMixer:
            return engine.bus(dispatched.cue.bus)
        case .environmentNode:
            return engine.environmentNode ?? engine.bus(dispatched.cue.bus)
        }
    }

    private func scheduleLooped(player: AVAudioPlayerNode, file: AVAudioFile, path: String) {
        // Re-schedule on completion to achieve a continuous loop. Critically
        // we use `.dataPlayedBack` rather than the default `.dataConsumed` —
        // dataConsumed fires the moment the file is read into the player's
        // input buffer (within milliseconds for a small file), so a recursive
        // re-schedule would queue thousands of identical files within seconds.
        // dataPlayedBack fires only when the buffer is actually finished playing.
        //
        // We look the player back up by `path` rather than capturing the
        // AVAudioPlayerNode (which isn't Sendable). If `stopLoop(path:)` ran
        // before playback finished, the lookup returns nil and we don't
        // re-schedule — natural lifecycle.
        // A restarted loop has a new player; the old one's completions stop here.
        let id = ObjectIdentifier(player)
        let file = AudioNodeQueue.Box(file)
        engine.nodes.schedule(file.value, on: player) { [weak self] in
            Task { @MainActor in
                guard let self, let current = self.loopPlayers[path], ObjectIdentifier(current) == id else { return }
                self.scheduleLooped(player: current, file: file.value, path: path)
            }
        }
    }

    /// The pooled node for the next one-shot on `bus`, and whether its last cue had ended.
    private func nextOneShotPlayer(
        on bus: AudioBus, buffer: AVAudioPCMBuffer, now: TimeInterval
    ) -> (AVAudioPlayerNode, Bool)? {
        guard let nodes = oneShotPool[bus], !nodes.isEmpty, var slots = poolSlots[bus] else { return nil }
        let index = OneShotPool.pick(slots, now: now, from: nextPoolIndex[bus] ?? 0)
        let wasFree = slots[index].endsAt <= now
        let seconds = Double(buffer.frameLength) / buffer.format.sampleRate
        slots[index] = OneShotPool.slot(seconds: seconds, now: now)
        poolSlots[bus] = slots
        nextPoolIndex[bus] = (index + 1) % nodes.count
        return (nodes[index], wasFree)
    }

    /// The pool nodes on `bus`, for tests.
    func oneShotNodes(on bus: AudioBus) -> [AVAudioPlayerNode] {
        oneShotPool[bus] ?? []
    }

    private func loadFile(at path: String) -> AVAudioFile? {
        if let cached = fileCache[path] { return cached }
        guard let url = url(for: path), let file = try? AVAudioFile(forReading: url) else { return nil }
        fileCache[path] = file
        return file
    }

    private func url(for path: String) -> URL? {
        // `path` is a relative manifest path like "music/lanterns-on-the-quay.caf".
        // `Bundle.url(forResource:...)` expects the *basename* without the
        // extension, plus an optional subdirectory — passing the full
        // "music/lanterns-on-the-quay" silently fails to find anything.
        //
        // Xcode's resource-bundling flattens the subdirectory structure by
        // default (every file lands at the .app root), so we try multiple
        // candidate locations in order of specificity: the original Audio/
        // subdirectory layout (in case future bundle layouts preserve it),
        // then the bus-named subdir alone, then the bundle root.
        let nsPath = path as NSString
        let basename = (nsPath.lastPathComponent as NSString).deletingPathExtension
        let ext = nsPath.pathExtension
        let subdir = nsPath.deletingLastPathComponent
        let candidates: [URL?] = [
            bundle.url(forResource: basename, withExtension: ext, subdirectory: "Audio/\(subdir)"),
            bundle.url(forResource: basename, withExtension: ext, subdirectory: subdir),
            bundle.url(forResource: basename, withExtension: ext)
        ]
        return candidates.compactMap(\.self).first
    }
}
