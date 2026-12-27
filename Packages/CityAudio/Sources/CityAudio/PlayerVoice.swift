import AVFoundation

/// One sound on its own `AVAudioPlayerNode`, attached and routed by
/// `EngineCuePlayer`: a building loop, or a music track played once. It
/// fades in and out so starting or stopping never clicks. Its node is
/// driven on the engine's node queue (#201).
@MainActor
final class PlayerVoice: LoopVoice {
    static let loopFadeSeconds = 0.25
    private let node: AVAudioPlayerNode
    private let file: AVAudioFile
    private let engine: AudioEngine
    private let volume: Float
    private let loops: Bool
    /// The frame of the file a loop starts at, asked when it starts.
    private let startFrame: () -> AVAudioFramePosition
    /// The share of `volume` it plays at.
    private var gain: Float = 1
    private var pan: Float = 0
    /// A voice starts once and stops once; a stopped voice's node is gone (#264).
    /// A re-schedule or fade-in from before the stop does nothing.
    private var phase = Phase.idle

    private enum Phase {
        case idle, playing, stopped
    }

    init(
        node: AVAudioPlayerNode, file: AVAudioFile, engine: AudioEngine, volume: Float, loops: Bool = true,
        startFrame: @escaping () -> AVAudioFramePosition = { 0 }
    ) {
        self.node = node
        self.file = file
        self.engine = engine
        self.volume = volume
        self.loops = loops
        self.startFrame = startFrame
    }

    func start() {
        start(fade: Self.loopFadeSeconds)
    }

    func setGain(_ gain: Float) {
        guard gain != self.gain else { return }
        self.gain = gain
        if phase == .playing { engine.nodes.ramp(node, to: volume * gain, over: Self.loopFadeSeconds) }
    }

    func setPan(_ pan: Float) {
        // With spatial audio off, every loop is centred.
        let heard = engine.isSpatialEnabled ? pan : 0
        guard heard != self.pan else { return }
        self.pan = heard
        engine.nodes.setPan(heard, of: node)
    }

    func stop() {
        stop(fade: Self.loopFadeSeconds)
    }

    func start(fade: Double) {
        guard phase == .idle else { return }
        phase = .playing
        engine.nodes.setVolume(fade > 0 ? 0 : volume * gain, of: node)
        if loops {
            // The rest of the file from the start frame, then whole copies.
            let from = startFrame()
            if from > 0 {
                engine.nodes.schedule(file, from: from, on: node)
            }
            // Two copies queued, one more each time one finishes: the next
            // copy is always waiting, so there's no gap at the wrap.
            schedule()
            schedule()
        } else {
            engine.nodes.schedule(file, on: node)
        }
        engine.nodes.play(node)
        engine.nodes.ramp(node, to: volume * gain, over: fade)
    }

    func stop(fade: Double) {
        guard phase != .stopped else { return }
        phase = .stopped
        let nodes = engine.nodes
        let target = AudioNodeQueue.Box((node, engine.underlyingEngine))
        nodes.ramp(node, to: 0, over: fade) {
            nodes.stopAndDetach(target.value.0, from: target.value.1)
        }
    }

    /// Queues the file again each time it finishes playing, while this
    /// generation is current. `.dataPlayedBack` fires when the buffer has
    /// actually played, not when it was read in.
    private func schedule() {
        engine.nodes.schedule(file, on: node) { [weak self] in
            Task { @MainActor in
                guard let self, self.phase == .playing else { return }
                self.schedule()
            }
        }
    }
}
