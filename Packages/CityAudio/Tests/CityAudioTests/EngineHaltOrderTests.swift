import AVFoundation
import Testing
@testable import CityAudio

// #899: `play()` on a node whose engine does not run closes the app. The engine pauses and stops
// on the node queue, so neither falls between a node's check and its `play()`.

/// The game's two ways to halt the engine, and what undoes each.
enum EngineHalt: CaseIterable {
    case stop, suspend

    func apply(to engine: AudioEngine) {
        switch self {
        case .stop: engine.stop()
        case .suspend: engine.suspend()
        }
    }

    func undo(on engine: AudioEngine) throws {
        switch self {
        case .stop: try engine.start()
        case .suspend: engine.resume()
        }
    }
}

/// A running engine with a player on the music bus that has nothing to play.
@MainActor
private struct Rig {
    let engine = AudioEngine()
    let trace = NodeTrace()
    let node = AVAudioPlayerNode()

    init() throws {
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1))
        engine.underlyingEngine.attach(node)
        engine.underlyingEngine.connect(node, to: engine.bus(.music), format: format)
        try engine.start()
        engine.nodes.trace = { [trace] in trace.record($0, $1) }
    }

    var isRunning: Bool {
        engine.underlyingEngine.isRunning
    }
}

@MainActor
@Test("a halt waits for the node calls queued before it", arguments: EngineHalt.allCases)
func aHaltWaitsForTheNodeCallsQueuedBeforeIt(halt: EngineHalt) throws {
    let rig = try Rig()
    defer { rig.engine.stop() }
    let gate = rig.engine.nodes.hold()
    rig.engine.nodes.play(rig.node)
    halt.apply(to: rig.engine)
    #expect(rig.isRunning, "the engine halted ahead of a call queued before")
    #expect(!rig.engine.isRunning)

    gate.signal()
    rig.engine.nodes.settle()
    #expect(rig.trace.steps == [.start])
    #expect(!rig.isRunning)
}

@MainActor
@Test("a node asked to play after a halt is not started", arguments: EngineHalt.allCases)
func aNodeAskedToPlayAfterAHaltIsNotStarted(halt: EngineHalt) throws {
    let rig = try Rig()
    defer { rig.engine.stop() }
    let gate = rig.engine.nodes.hold()
    halt.apply(to: rig.engine)
    rig.engine.nodes.play(rig.node)
    gate.signal()
    rig.engine.nodes.settle()
    #expect(rig.trace.steps == [.skipStart])
}

@MainActor
@Test("a start overtakes a halt still waiting for its turn", arguments: EngineHalt.allCases)
func aStartOvertakesAHaltStillWaiting(halt: EngineHalt) throws {
    let rig = try Rig()
    defer { rig.engine.stop() }
    let gate = rig.engine.nodes.hold()
    halt.apply(to: rig.engine)
    try halt.undo(on: rig.engine)
    gate.signal()
    rig.engine.nodes.settle()
    #expect(rig.isRunning)
    #expect(rig.engine.isRunning)
}
