import AVFoundation
import Foundation
import os

private let log = Logger(subsystem: "com.cedricziel.citybuilder", category: "Audio")

/// The one serial queue every call on the engine's player nodes runs on: one-shots, loops and music
/// alike. A node is then driven from one thread, `AVAudioPlayerNode.play()`, which waits for the
/// engine's next I/O cycle, never runs on the main thread, and a node's calls run in the order they
/// were made, so a queued `play()` never comes after the node's detach (#191, #201).
final class AudioNodeQueue: @unchecked Sendable {
    enum Step: Equatable, Sendable {
        case stop, schedule, start, skipStart, volume, detach, drop
    }

    let queue = DispatchQueue(label: "citybuilder.audio.nodes", qos: .userInteractive)
    /// Each step taken on a node, on `queue`, for tests.
    var trace: (@Sendable (ObjectIdentifier, Step) -> Void)?
    private let currentRun = OSAllocatedUnfairLock<Int?>(initialState: nil)
    /// Guards the engine's starts against its halts on the queue.
    private let startLock = NSLock()
    /// The starts so far, under `startLock`.
    private var starts = 0

    /// The engine's run while it runs, nil while it is stopped. Set on the engine's thread, read on
    /// the queue, so a call queued under one run can tell the engine has stopped or started again.
    var liveRun: Int? {
        get { currentRun.withLock { $0 } }
        set { currentRun.withLock { $0 = newValue } }
    }

    /// Starts `engine` at once, on the caller's thread: a start can't make a `play()` throw.
    func start(_ engine: AVAudioEngine) throws {
        try startLock.withLock {
            try engine.start()
            starts += 1
        }
    }

    /// Pauses or stops `engine` after every node call queued before, so neither lands between a
    /// node's check and its `play()`. Dropped if the engine is started before its turn.
    func halt(_ engine: AVAudioEngine, _ body: @escaping @Sendable (AVAudioEngine) -> Void) {
        let asked = startLock.withLock { starts }
        let engine = Box(engine)
        queue.async { [self] in
            startLock.withLock {
                if starts == asked { body(engine.value) }
            }
        }
    }

    /// Returns once every call queued so far has run, without holding up the caller's thread.
    func settled() async {
        await withCheckedContinuation { done in queue.async { done.resume() } }
    }

    /// A file, or the rest of one from `start`, waiting on a node.
    private struct Queued {
        let file: AVAudioFile
        let start: AVAudioFramePosition
        let finished: (@Sendable () -> Void)?
    }

    /// What a loop or music node has been asked to do, kept to start it again.
    private struct Voice {
        let node: AVAudioPlayerNode
        var files: [Queued] = []
        var wantsPlay = false
        /// New for every voice and every restart, as stopping a node completes files that haven't
        /// played, and a freed node's key can come back.
        var generation: Int
    }

    /// One connection on a node's way to the main mixer.
    private struct Link {
        let from: AVAudioNode
        let to: AVAudioNode
        let format: AVAudioFormat?
    }

    /// The way each player node was wired, on the queue only, to wire it again.
    private var routes: [ObjectIdentifier: [Link]] = [:]

    /// Read and written on the queue only.
    private var voices: [ObjectIdentifier: Voice] = [:]
    /// The last generation handed out, on the queue only.
    private var generations = 0

    private func nextGeneration() -> Int {
        generations += 1
        return generations
    }

    private func voice(of node: AVAudioPlayerNode) -> Voice {
        voices[ObjectIdentifier(node)] ?? Voice(node: node, generation: nextGeneration())
    }

    func note(_ node: AVAudioNode, _ step: Step) {
        trace?(ObjectIdentifier(node), step)
    }

    /// Runs `body` with `node` on the queue.
    func run(_ node: AVAudioPlayerNode, _ body: @escaping @Sendable (AVAudioPlayerNode) -> Void) {
        let box = Box(node)
        queue.async { body(box.value) }
    }

    /// Starts `node`, or leaves it for `startWaiting` while its engine is stopped.
    func play(_ node: AVAudioPlayerNode) {
        run(node) { [self] node in
            var voice = voice(of: node)
            voice.wantsPlay = true
            voices[ObjectIdentifier(node)] = voice
            startIfRunning(node)
        }
    }

    /// Starts the nodes that should play, once their engine runs again. After a pause, only those
    /// that never started need it. After a stop, a node still says it plays and renders silence, so
    /// with `rescheduling` each is stopped, given its files again and started.
    func startWaiting(rescheduling: Bool) {
        queue.async { [self] in
            for (id, voice) in voices where voice.wantsPlay && voice.node.engine?.isRunning == true {
                if rescheduling {
                    voices[id]?.generation = nextGeneration()
                    voice.node.stop()
                    note(voice.node, .stop)
                    for queued in voice.files {
                        enqueue(queued, on: voice.node)
                    }
                }
                if !voice.node.isPlaying { startIfRunning(voice.node) }
            }
        }
    }

    /// Starts `node` now, on the queue, unless its engine has stopped or it has no way to the main
    /// mixer; whether it started.
    @discardableResult
    func startIfRunning(_ node: AVAudioPlayerNode) -> Bool {
        // `play()` on a node that leads nowhere, or whose engine is not running, throws, which
        // closes the app. The engine is looked at last: the system stops it off this queue.
        guard connect(node), node.engine?.isRunning == true else {
            note(node, .skipStart)
            return false
        }
        node.play()
        note(node, .start)
        return true
    }

    /// Whether `node` has a way to its engine's main mixer, wiring it again where one is missing.
    /// On the queue. A few lookups, as it runs before every start and schedule.
    @discardableResult
    func connect(_ node: AVAudioPlayerNode) -> Bool {
        guard let engine = node.engine else { return false }
        if leadsToMainMixer(node, in: engine) { return true }
        for link in routes[ObjectIdentifier(node)] ?? [] where link.from.engine === engine && link.to.engine === engine {
            if engine.outputConnectionPoints(for: link.from, outputBus: 0).first?.node !== link.to {
                engine.connect(link.from, to: link.to, format: link.format)
            }
        }
        let connected = leadsToMainMixer(node, in: engine)
        if connected {
            log.error("Wired a sound's way to the output again")
        } else {
            log.error("Left out a sound with no way to the output")
        }
        return connected
    }

    private func leadsToMainMixer(_ node: AVAudioNode, in engine: AVAudioEngine) -> Bool {
        let main = engine.mainMixerNode
        var current = node
        // The longest way has three connections: player, beds of work, bus, main mixer.
        for _ in 0 ..< 3 {
            guard let next = engine.outputConnectionPoints(for: current, outputBus: 0).first?.node else { return false }
            if next === main { return true }
            current = next
        }
        return false
    }

    /// Notes that `node` feeds `output`, which leads to the main mixer, through `onward` if given.
    func route(
        _ node: AVAudioPlayerNode, in engine: AVAudioEngine, feeding output: AVAudioNode, format: AVAudioFormat,
        onward: AVAudioNode? = nil
    ) {
        let graph = Box((engine, output, format, onward))
        run(node) { [self] node in
            let (engine, output, format, onward) = graph.value
            let way: [AVAudioNode?] = [output, onward, engine.mainMixerNode]
            let mixers = way.compactMap(\.self)
            routes[ObjectIdentifier(node)] = [Link(from: node, to: output, format: format)]
                + zip(mixers, mixers.dropFirst()).map { Link(from: $0, to: $1, format: nil) }
        }
    }

    func setVolume(_ volume: Float, of node: AVAudioPlayerNode) {
        run(node) { [self] node in
            node.volume = volume
            note(node, .volume)
        }
    }

    /// Queues `file` on `node`; `finished` runs once it has played back.
    func schedule(_ file: AVAudioFile, on node: AVAudioPlayerNode, finished: (@Sendable () -> Void)? = nil) {
        let file = Box(file)
        run(node) { [self] node in
            keep(Queued(file: file.value, start: 0, finished: finished), on: node)
        }
    }

    /// Queues `file` on `node` from `frame` to its end.
    func schedule(_ file: AVAudioFile, from frame: AVAudioFramePosition, on node: AVAudioPlayerNode) {
        let file = Box(file)
        run(node) { [self] node in
            guard file.value.length > frame else { return }
            keep(Queued(file: file.value, start: frame, finished: nil), on: node)
        }
    }

    /// Records `queued`, so a restart can give it to `node` again, and queues it.
    private func keep(_ queued: Queued, on node: AVAudioPlayerNode) {
        var voice = voice(of: node)
        voice.files.append(queued)
        voices[ObjectIdentifier(node)] = voice
        enqueue(queued, on: node)
    }

    /// Volume steps per second of a ramp: fine enough not to be heard.
    private static let stepsPerSecond = 40.0
    /// Each node's latest ramp, on the queue, so a new one takes over from one still running.
    private var ramps: [ObjectIdentifier: Int] = [:]

    /// Moves `node` to `target` over `seconds`, then runs `finished`. The steps run on the queue,
    /// so a camera moving ten times a second costs the main thread nothing.
    func ramp(
        _ node: AVAudioPlayerNode, to target: Float, over seconds: Double,
        then finished: (@Sendable () -> Void)? = nil
    ) {
        run(node) { [self] node in
            let turn = nextGeneration()
            ramps[ObjectIdentifier(node)] = turn
            let steps = max(1, Int((seconds * Self.stepsPerSecond).rounded()))
            let ramp = Ramp(
                node: node, turn: turn, start: node.volume, target: target, steps: steps,
                interval: seconds / Double(steps), finished: finished
            )
            step(ramp, 1)
        }
    }

    private struct Ramp: @unchecked Sendable {
        let node: AVAudioPlayerNode
        let turn: Int
        let start: Float
        let target: Float
        let steps: Int
        let interval: Double
        let finished: (@Sendable () -> Void)?
    }

    private func step(_ ramp: Ramp, _ index: Int) {
        queue.asyncAfter(deadline: .now() + ramp.interval) { [self] in
            guard ramps[ObjectIdentifier(ramp.node)] == ramp.turn else { return }
            ramp.node.volume = ramp.start + (ramp.target - ramp.start) * Float(index) / Float(ramp.steps)
            note(ramp.node, .volume)
            if index < ramp.steps {
                step(ramp, index + 1)
            } else {
                ramp.finished?()
            }
        }
    }

    /// Attaches `node` to `engine` and feeds it into `output`, before any call queued after. A
    /// mixer named by `output` is connected to `onward` if it feeds nothing yet.
    func attach(
        _ node: AVAudioPlayerNode, to engine: AVAudioEngine, feeding output: AVAudioNode, format: AVAudioFormat,
        onward: AVAudioNode? = nil
    ) {
        route(node, in: engine, feeding: output, format: format, onward: onward)
        let graph = Box((engine, output, format, onward))
        run(node) { node in
            let (engine, output, format, onward) = graph.value
            engine.attach(node)
            engine.connect(node, to: output, format: format)
            if let onward, engine.outputConnectionPoints(for: output, outputBus: 0).isEmpty {
                engine.connect(output, to: onward, format: nil)
            }
        }
    }

    func setPan(_ pan: Float, of node: AVAudioPlayerNode) {
        run(node) { $0.pan = pan }
    }

    private func enqueue(_ queued: Queued, on node: AVAudioPlayerNode) {
        let id = ObjectIdentifier(node)
        guard let generation = voices[id]?.generation else { return }
        // Scheduling needs the node's format, which comes with its connection.
        connect(node)
        let finished = queued.finished
        let completed: @Sendable (AVAudioPlayerNodeCompletionCallbackType) -> Void = { [weak self] _ in
            // Off the queue: a node's `stop()` waits for its completions.
            self?.queue.async { self?.completeFile(of: id, generation: generation, finished: finished) }
        }
        if queued.start == 0 {
            node.scheduleFile(queued.file, at: nil, completionCallbackType: .dataPlayedBack, completionHandler: completed)
        } else {
            node.scheduleSegment(
                queued.file, startingFrame: queued.start,
                frameCount: AVAudioFrameCount(queued.file.length - queued.start), at: nil,
                completionCallbackType: .dataPlayedBack, completionHandler: completed
            )
        }
        note(node, .schedule)
    }

    /// A file queued under `generation` has completed; on the queue. One from before a restart, or
    /// from a voice since gone, is dropped.
    func completeFile(of id: ObjectIdentifier, generation: Int, finished: (@Sendable () -> Void)?) {
        guard voices[id]?.generation == generation, voices[id]?.files.isEmpty == false else { return }
        voices[id]?.files.removeFirst()
        finished?()
    }

    /// The generation and queued files of `node`'s voice, on the queue, for tests.
    func queued(on node: AVAudioPlayerNode) -> (generation: Int, files: Int)? {
        voices[ObjectIdentifier(node)].map { ($0.generation, $0.files.count) }
    }

    /// Stops `node` and detaches it from `engine`, after every call queued before.
    func stopAndDetach(_ node: AVAudioPlayerNode, from engine: AVAudioEngine) {
        let engine = Box(engine)
        run(node) { [self] node in
            voices[ObjectIdentifier(node)] = nil
            routes[ObjectIdentifier(node)] = nil
            ramps[ObjectIdentifier(node)] = nil
            node.stop()
            note(node, .stop)
            guard node.engine === engine.value else { return }
            engine.value.detach(node)
            note(node, .detach)
        }
    }

    /// A value handed to the queue, which alone uses it from then on.
    struct Box<Value>: @unchecked Sendable {
        let value: Value

        init(_ value: Value) {
            self.value = value
        }
    }
}
