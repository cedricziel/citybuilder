import AVFoundation
import CityCore
import Foundation
import Testing
@testable import CityAudio

// #870: after the engine's `stop()` and `start()` a player reports that it plays and renders
// silence. The engine renders offline here, so nothing is heard and the output can be measured.

/// A tone as `tune.caf`, a second long for loops, and as `tap.caf`, short enough for an effect to be
/// read whole in one go.
@MainActor
private let toneBundle: Bundle? = {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("audible-after-return-tests")
    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    guard let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1) else { return nil }
    for (name, frames) in [("tune.caf", 44100), ("tap.caf", 4410)] {
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames)),
              let samples = buffer.floatChannelData?[0],
              let file = try? AVAudioFile(forWriting: url.appendingPathComponent(name), settings: format.settings)
        else { return nil }
        buffer.frameLength = AVAudioFrameCount(frames)
        for frame in 0 ..< frames {
            samples[frame] = 0.5 * sin(Float(frame) * 2 * .pi * 440 / 44100)
        }
        try? file.write(from: buffer)
        // Until it is closed, the header says it is empty to whoever opens it next.
        file.close()
    }
    return Bundle(url: url)
}()

/// What plays: a building's loop, a music track or an ambient bed, each started as the game does.
enum PlayedSound: CaseIterable {
    case workshop, music, bed
}

@MainActor
private final class Offline {
    let engine = AudioEngine()
    let player: EngineCuePlayer
    lazy var quiet = QuietWhenAway(engine: engine)

    init(_ sound: PlayedSound) async throws {
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2))
        try engine.underlyingEngine.enableManualRenderingMode(.offline, format: format, maximumFrameCount: 4096)
        player = try EngineCuePlayer(engine: engine, bundle: #require(toneBundle))
        switch sound {
        case .music:
            player.playMusic("tune.caf", fade: 0, loops: true)
        case .workshop, .bed:
            let cue = Bindings.Cue(file: "tune.caf", bus: sound == .bed ? .ambient : .loop, loop: true)
            player.play(DispatchedCue(cue: cue, entity: sound == .bed ? nil : EntityID(raw: 1)))
        }
        // A workshop fades in, later than usual while other tests hold the main actor.
        for _ in 0 ..< 200 where try volume() < 1 {
            try await Task.sleep(for: .seconds(0.05))
        }
    }

    /// The volume of the one playing node.
    private func volume() throws -> Float {
        // A loop's player is attached on the node queue.
        engine.nodes.queue.sync {}
        let node = try #require(engine.underlyingEngine.attachedNodes.lazy.compactMap { $0 as? AVAudioPlayerNode }.first)
        let boxed = AudioNodeQueue.Box(node)
        return engine.nodes.queue.sync { boxed.value.volume }
    }

    /// Goes out of sight, rendering as the hardware would until the engine has stopped.
    func leave() async throws {
        quiet.setInSight(false)
        for _ in 0 ..< 200 where !engine.isSuspended {
            _ = try peak(buffers: 1)
            try await Task.sleep(for: .seconds(0.01))
        }
        #expect(engine.isSuspended)
    }

    /// The loudest sample of the next second or so.
    func peak(buffers: Int = 12) throws -> Float {
        engine.nodes.settle()
        let out = try #require(AVAudioPCMBuffer(pcmFormat: engine.underlyingEngine.manualRenderingFormat, frameCapacity: 4096))
        var peak: Float = 0
        for _ in 0 ..< buffers {
            #expect(try engine.underlyingEngine.renderOffline(4096, to: out) == .success)
            let samples = try #require(out.floatChannelData?[0])
            for frame in 0 ..< Int(out.frameLength) {
                peak = max(peak, abs(samples[frame]))
            }
        }
        return peak
    }

    /// Out of sight and back, without waiting for the fade.
    func leaveAndReturn(meanwhile: () async -> Void = {}) async throws {
        try await leave()
        await meanwhile()
        quiet.setInSight(true)
        quiet.returnFade.jump(to: 1)
    }
}

@MainActor
@Test("scenario: sound is heard again after a return", arguments: PlayedSound.allCases)
func heardAfterReturn(sound: PlayedSound) async throws {
    let rig = try await Offline(sound)
    defer { rig.engine.stop() }
    let before = try rig.peak()
    #expect(before > 0.1)
    try await rig.leaveAndReturn()
    #expect(try rig.peak() > before / 2)
}

@MainActor
@Test("scenario: sound is heard again after the system stopped the engine while away", arguments: PlayedSound.allCases)
func heardAfterSystemStopWhileAway(sound: PlayedSound) async throws {
    let rig = try await Offline(sound)
    defer { rig.engine.stop() }
    let before = try rig.peak()
    try await rig.leaveAndReturn { await changeConfiguration(of: rig.engine) }
    #expect(try rig.peak() > before / 2)
}

@MainActor
@Test("scenario: sound is heard again after an interruption", arguments: PlayedSound.allCases)
func heardAfterInterruption(sound: PlayedSound) async throws {
    let rig = try await Offline(sound)
    defer { rig.engine.stop() }
    let before = try rig.peak()
    // What `PlatformAudioSession` does when a call begins and ends.
    rig.engine.stop()
    try rig.engine.start()
    #expect(try rig.peak() > before / 2)
}

@MainActor
@Test("scenario: sound is heard again after an output change", arguments: PlayedSound.allCases)
func heardAfterOutputChange(sound: PlayedSound) async throws {
    let rig = try await Offline(sound)
    defer { rig.engine.stop() }
    let before = try rig.peak()
    await changeConfiguration(of: rig.engine)
    #expect(try rig.peak() > before / 2)
}

@MainActor
@Test("a late completion leaves a new voice under the same key alone")
func lateCompletionLeavesANewVoiceAlone() throws {
    let engine = AudioEngine()
    let url = try #require(toneBundle?.url(forResource: "tune", withExtension: "caf"))
    let file = try AVAudioFile(forReading: url)
    let node = AVAudioPlayerNode()
    func attach() {
        engine.underlyingEngine.attach(node)
        engine.underlyingEngine.connect(node, to: engine.bus(.music), format: file.processingFormat)
    }
    func queued() -> (generation: Int, files: Int)? {
        let boxed = AudioNodeQueue.Box(node)
        return engine.nodes.queue.sync { engine.nodes.queued(on: boxed.value) }
    }

    attach()
    engine.nodes.schedule(file, on: node)
    let old = try #require(queued()).generation
    // The node goes, and another voice takes its key, as a new node at a freed one's address would.
    engine.nodes.stopAndDetach(node, from: engine.underlyingEngine)
    engine.nodes.settle()
    attach()
    engine.nodes.schedule(file, on: node)
    #expect(try #require(queued()).generation != old)

    let finished = NodeTrace()
    let id = ObjectIdentifier(node)
    let nodes = engine.nodes
    nodes.queue.sync {
        nodes.completeFile(of: id, generation: old) { finished.record(id, .drop) }
    }
    #expect(finished.steps.isEmpty)
    #expect(try #require(queued()).files == 1)
}

@MainActor
@Test("a completion with nothing left queued does nothing")
func completionWithNothingQueued() throws {
    let engine = AudioEngine()
    let node = AVAudioPlayerNode()
    let boxed = AudioNodeQueue.Box(node)
    engine.underlyingEngine.attach(node)
    engine.nodes.play(node)
    let generation = try #require(engine.nodes.queue.sync { engine.nodes.queued(on: boxed.value) }).generation
    let id = ObjectIdentifier(node)
    let nodes = engine.nodes
    let finished = NodeTrace()
    nodes.queue.sync {
        nodes.completeFile(of: id, generation: generation) { finished.record(id, .drop) }
    }
    #expect(finished.steps.isEmpty)
}

@MainActor
@Test("scenario: a return starts from silence", arguments: PlayedSound.allCases)
func returnStartsFromSilence(sound: PlayedSound) async throws {
    let rig = try await Offline(sound)
    defer { rig.engine.stop() }
    #expect(try rig.peak() > 0.1)
    try await rig.leave()
    rig.quiet.setInSight(true)
    // Nothing on the main actor runs between the return and these buffers, so the fade hasn't
    // moved: every sample is from before it.
    #expect(try rig.peak() < 0.001)
}

enum EffectLevel: CaseIterable {
    case muted, turnedDown, audible
}

@MainActor
@Test("scenario: an effect played while muted is not scheduled", arguments: EffectLevel.allCases)
func mutedEffectIsSilent(level: EffectLevel) throws {
    let engine = AudioEngine()
    let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2))
    try engine.underlyingEngine.enableManualRenderingMode(.offline, format: format, maximumFrameCount: 4096)
    if level == .muted { engine.isMuted = true }
    if level == .turnedDown { engine.setVolume(0, on: .sfx) }
    let player = try EngineCuePlayer(engine: engine, bundle: #require(toneBundle))
    defer { engine.stop() }
    let trace = NodeTrace()
    engine.nodes.trace = { trace.record($0, $1) }
    // As in the game, the engine has been rendering for a while when the cue arrives.
    let out = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 4096))
    try engine.start()
    for _ in 0 ..< 4 {
        #expect(try engine.underlyingEngine.renderOffline(4096, to: out) == .success)
    }
    player.play(DispatchedCue(cue: Bindings.Cue(file: "tap.caf", bus: .sfx)))
    player.oneShots.nodes.settle()
    for _ in 0 ..< 4 {
        #expect(try engine.underlyingEngine.renderOffline(4096, to: out) == .success)
        let samples = try #require(out.floatChannelData?[0])
        if level != .audible { #expect((0 ..< Int(out.frameLength)).allSatisfy { samples[$0] == 0 }) }
    }
    // The blip of the running game doesn't show offline, so also: no player was given the effect.
    #expect(trace.steps.contains(.schedule) == (level == .audible))
}

@MainActor
@Test("scenario: an effect cued as the return fade starts is not scheduled", arguments: [0, 0.4, 0.5, 1] as [Float])
func effectAtTheStartOfTheReturnFade(gain: Float) async throws {
    let engine = AudioEngine()
    let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2))
    try engine.underlyingEngine.enableManualRenderingMode(.offline, format: format, maximumFrameCount: 4096)
    let player = try EngineCuePlayer(engine: engine, bundle: #require(toneBundle))
    let quiet = QuietWhenAway(engine: engine)
    defer { engine.stop() }
    try engine.start()
    quiet.setInSight(false)
    for _ in 0 ..< 200 where !engine.isSuspended {
        try await Task.sleep(for: .seconds(0.01))
    }
    quiet.setInSight(true)
    // Where the fade has got to when the cue arrives.
    quiet.returnFade.jump(to: gain)
    let trace = NodeTrace()
    engine.nodes.trace = { trace.record($0, $1) }
    player.play(DispatchedCue(cue: Bindings.Cue(file: "tap.caf", bus: .sfx)))
    engine.nodes.settle()
    #expect(trace.steps.contains(.schedule) == (gain >= 0.5))
}

@MainActor
@Test("a loop's later start is kept for a restart, so workshops don't fall into step")
func laterStartIsKept() throws {
    let engine = AudioEngine()
    let url = try #require(toneBundle?.url(forResource: "tune", withExtension: "caf"))
    let file = try AVAudioFile(forReading: url)
    let node = AVAudioPlayerNode()
    engine.underlyingEngine.attach(node)
    engine.underlyingEngine.connect(node, to: engine.bus(.loop), format: file.processingFormat)
    engine.nodes.schedule(file, from: 100, on: node)
    let boxed = AudioNodeQueue.Box(node)
    #expect(engine.nodes.queue.sync { engine.nodes.queued(on: boxed.value) }?.files == 1)
}
