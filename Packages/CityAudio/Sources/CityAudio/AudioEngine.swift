import AVFoundation
import Foundation

/// AVAudioEngine wrapper exposing the four mixer buses (`music`, `sfx`,
/// `loop`, `ambient`) defined by `AudioBus`. Per spec `audio-playback`
/// "Four-bus mixer engine" and design D4.
///
/// The engine is **lazy** — the underlying `AVAudioEngine` is not started
/// until the first call to `play(...)` (or `start()` directly). This keeps
/// silent cold-launches free of audio-session activation and the ~100 ms
/// engine startup cost.
///
/// When `spatialEnabled` is true (the default), building loops lean toward
/// their side of the screen; `EntityLoopMixer` places them. Every bus
/// connects to the main mixer.
public final class AudioEngine: @unchecked Sendable {
    private let engine: AVAudioEngine
    private let buses: [AudioBus: AVAudioMixerNode]
    /// Beds of work that play at the ambient volume and pause with the workshops.
    let workBeds = AVAudioMixerNode()
    private var started = false {
        didSet { nodes.liveRun = started ? runCount : nil }
    }

    private var muted: Bool = false
    /// Each bus's volume as set, apart from mute and ducking.
    private var levels: [AudioBus: Float] = [:]
    private var spatialEnabled: Bool
    /// The system stops the engine when the output hardware changes (#206).
    private var configurationObserver: NSObjectProtocol?
    /// The queue every player node call runs on.
    let nodes = AudioNodeQueue()

    /// True while the app is out of sight: the engine is stopped and stays stopped, whoever asks it
    /// to start.
    private(set) var isSuspended = false
    /// Whether to start the engine again on `resume()`.
    private var isWanted = false
    /// The engine stopped, rather than paused, so its players must be given their files again.
    private var lostPlayers = false

    /// A factor on the work, for a paused game: the loop bus, where the workshops play, and the
    /// beds of work.
    var workGain: Float = 1 {
        didSet {
            apply(.loop)
            workBeds.outputVolume = workGain
        }
    }

    /// A factor on everything, for fading back in.
    var outputGain: Float = 1 {
        didSet { engine.mainMixerNode.outputVolume = outputGain }
    }

    public init(spatialEnabled: Bool = true) {
        let engine = AVAudioEngine()
        var buses: [AudioBus: AVAudioMixerNode] = [:]
        for bus in AudioBus.allCases {
            let mixer = AVAudioMixerNode()
            engine.attach(mixer)
            buses[bus] = mixer
        }
        self.engine = engine
        self.buses = buses
        self.spatialEnabled = spatialEnabled
        wireBuses()
        engine.attach(workBeds)
        // The engine posts from a queue of its own, which an engine call on the main thread may wait
        // for. With a `queue`, the post would wait for the main thread in turn (#549).
        configurationObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: nil
        ) { [weak self] _ in
            Task { @MainActor in
                self?.restartAfterConfigurationChange()
            }
        }
    }

    deinit {
        if let configurationObserver {
            NotificationCenter.default.removeObserver(configurationObserver)
        }
    }

    /// Starts the engine again, as a new run, after the system stopped it for a hardware change,
    /// if it was meant to be running. Player nodes pick up where they were; the one-shot pool
    /// starts its nodes again on the next cue. It runs some time after the change, so the game may
    /// have stopped the engine since, or an earlier change may have restarted it.
    func restartAfterConfigurationChange() {
        guard !engine.isRunning else { return }
        lostPlayers = true
        guard started else { return }
        started = false
        try? start()
    }

    /// Returns the `AVAudioMixerNode` for the named bus. Callers can read
    /// `outputVolume` and connect player nodes; volume is normally set via
    /// `setVolume(_:on:)` so observers see one source of truth.
    public func bus(_ bus: AudioBus) -> AVAudioMixerNode {
        // Safe to force-unwrap: every `AudioBus.allCases` value is registered
        // in the dictionary at init time.
        guard let mixer = buses[bus] else {
            preconditionFailure("AudioEngine: missing bus \(bus) — should be impossible by construction")
        }
        return mixer
    }

    /// True once `start()` has been called (lazily or explicitly).
    public var isRunning: Bool {
        started
    }

    /// Counts the starts. Players started under an earlier run were stopped with the engine.
    public private(set) var runCount = 0

    /// Whether loops are heard from their side of the screen.
    public var isSpatialEnabled: Bool {
        spatialEnabled
    }

    /// Told when `isSpatialEnabled` changes, so what plays can be placed again.
    @MainActor var onSpatialChange: (@MainActor () -> Void)?

    /// The underlying `AVAudioEngine`. Exposed so the cue player can
    /// `attach` and `connect` player nodes against it without each caller
    /// needing to thread the engine through.
    public var underlyingEngine: AVAudioEngine {
        engine
    }

    /// Master mute. Sets every bus's `outputVolume` to 0 when true; restores
    /// the configured per-bus volume when set to false. Independent of the
    /// engine running state.
    public var isMuted: Bool {
        get { muted }
        set {
            muted = newValue
            applyVolumes()
        }
    }

    /// A factor on the music bus's volume, for ducking. It leaves the set volume alone.
    var musicGain: Float = 1 {
        didSet { apply(.music) }
    }

    /// Starts the underlying `AVAudioEngine` if not already running. Safe
    /// to call repeatedly. Throws if AVAudioEngine fails to start (rare;
    /// usually an audio-session configuration error on iOS).
    public func start() throws {
        if isSuspended {
            isWanted = true
            return
        }
        guard !started else { return }
        try nodes.start(engine)
        runCount += 1
        started = true
        nodes.startWaiting(rescheduling: lostPlayers)
        lostPlayers = false
    }

    /// Under this share of the way through a fade from silence, a new effect is left out.
    static let quietestOutputForEffects: Float = 0.5

    /// Whether an effect started on `bus` now would be heard as meant. A new player's first samples
    /// pass at full volume, so not while muted, turned down to nothing or barely faded in.
    func isAudible(_ bus: AudioBus) -> Bool {
        !muted && (levels[bus] ?? 1) > 0 && outputGain >= Self.quietestOutputForEffects
    }

    /// Stops the hardware until `resume()`. A pause, not a stop, so every player keeps its place.
    func suspend() {
        guard !isSuspended else { return }
        isWanted = started
        nodes.halt(engine) { $0.pause() }
        started = false
        isSuspended = true
    }

    /// Ends a suspension, starting the engine if sound is on, it ran before, or it was asked for
    /// since. An interruption may have stopped it with no word that it may go on.
    func resume() {
        guard isSuspended else { return }
        isSuspended = false
        if isWanted || !muted { try? start() }
    }

    /// Sets the volume on `bus` to `volume` (0.0–1.0). If muted, the
    /// underlying mixer volume is held at 0 but the desired value is
    /// remembered so unmuting restores it. (Phase 1: a future Settings model
    /// will carry the per-bus values; this method just applies them.)
    public func setVolume(_ volume: Float, on bus: AudioBus) {
        levels[bus] = max(0.0, min(1.0, volume))
        apply(bus)
    }

    /// Engine teardown — called by tests, by app shells on backgrounding,
    /// or when the audio engine needs to be reconfigured (e.g., spatial
    /// audio insertion in a future change).
    public func stop() {
        isWanted = false
        // Also a paused engine, which `started` doesn't count.
        guard runCount > 0 else { return }
        nodes.halt(engine) { $0.stop() }
        started = false
        lostPlayers = true
    }

    /// Turns placing loops left and right on or off. How loud they are follows the screen either
    /// way. Idempotent.
    @MainActor
    public func setSpatialEnabled(_ enabled: Bool) {
        guard spatialEnabled != enabled else { return }
        spatialEnabled = enabled
        onSpatialChange?()
    }

    private func wireBuses() {
        for bus in AudioBus.allCases {
            guard let mixer = buses[bus] else { continue }
            engine.connect(mixer, to: engine.mainMixerNode, format: nil)
        }
    }

    private func applyVolumes() {
        AudioBus.allCases.forEach(apply)
    }

    private func factor(on bus: AudioBus) -> Float {
        switch bus {
        case .music: musicGain
        case .loop: workGain
        default: 1
        }
    }

    private func apply(_ bus: AudioBus) {
        buses[bus]?.outputVolume = muted ? 0 : (levels[bus] ?? 1) * factor(on: bus)
    }
}
