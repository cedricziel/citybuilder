import AVFoundation
import Foundation
import Testing
@testable import CityAudio

// #191: one-shot pool nodes are driven from one serial queue, never from the calling thread, which
// is the main thread during `GameSession.step`.

/// One 50 ms silent `blip.wav`.
@MainActor
private let blipBundle = silentBundle(folder: "one-shot-start-tests", file: "blip.wav", seconds: 0.05)

private let blip = DispatchedCue(cue: Bindings.Cue(file: "sfx/blip.wav", bus: .sfx))

/// A cue player whose driver steps are traced.
@MainActor
private final class Rig {
    let engine = AudioEngine()
    let trace = NodeTrace()
    let player: EngineCuePlayer

    init(poolSize: Int) throws {
        player = try EngineCuePlayer(engine: engine, bundle: #require(blipBundle), oneShotPoolSize: poolSize)
        engine.nodes.trace = { [trace] in trace.record($0, $1) }
    }

    /// Blips played so far.
    private var plays = 0

    /// Plays `count` blips back to back, after checking the engine came up. Each blip is a cue of its
    /// own, as if for another event, unless `event` names the one they share: these tests drive the
    /// pool, and repeats of one cue are held back.
    func play(_ count: Int, event: String? = nil) throws {
        for _ in 0 ..< count {
            plays += 1
            player.play(DispatchedCue(cue: blip.cue, event: event ?? "blip-\(plays)"))
            try #require(engine.isRunning, "no audio output to test against")
        }
    }

    /// Waits until the driver has handled every cue so far.
    func settle() {
        engine.nodes.settle()
    }

    /// Holds the driver's queue for `seconds`, as a slow start would.
    func stall(_ seconds: Double) {
        engine.nodes.queue.async { Thread.sleep(forTimeInterval: seconds) }
    }

    /// Holds the driver's queue until the returned gate is signalled.
    func hold() -> DispatchSemaphore {
        engine.nodes.hold()
    }
}

@MainActor
@Test("one-shot nodes are driven off the calling thread")
func oneShotNodesAreDrivenOffTheCallingThread() throws {
    let rig = try Rig(poolSize: 2)
    defer { rig.engine.stop() }
    try rig.play(2)
    rig.settle()
    #expect(rig.trace.steps == [.stop, .schedule, .start, .stop, .schedule, .start])
    #expect(!rig.trace.anyOnMain)
}

@MainActor
@Test("a free running node only schedules the next one-shot")
func freeRunningNodeOnlySchedulesTheNextOneShot() throws {
    let rig = try Rig(poolSize: 4)
    defer { rig.engine.stop() }
    try rig.play(4)
    rig.settle()
    Thread.sleep(forTimeInterval: 0.08)
    try rig.play(4)
    rig.settle()
    #expect(rig.trace.steps.suffix(4) == Array(repeating: .schedule, count: 4))
}

@MainActor
@Test("a cue on a running node waits for an earlier cue's start")
func cueOnARunningNodeWaitsForAnEarlierStart() throws {
    let rig = try Rig(poolSize: 2)
    defer { rig.engine.stop() }
    try rig.play(1)
    rig.settle()
    Thread.sleep(forTimeInterval: 0.08)
    // The next cue goes to the second node, which has never started; the one after to the first,
    // which runs and is free again. Its schedule must wait for the second node's start.
    rig.stall(0.05)
    try rig.play(2)
    rig.settle()
    let first = rig.trace.nodes[0]
    #expect(rig.trace.steps.suffix(4) == [.stop, .schedule, .start, .schedule])
    #expect(rig.trace.nodes.suffix(4) == [rig.trace.nodes[3], rig.trace.nodes[3], rig.trace.nodes[3], first])
}

@MainActor
@Test("a cue behind a queued start on the same node doesn't drop it")
func cueBehindAQueuedStartKeepsIt() throws {
    let rig = try Rig(poolSize: 1)
    defer { rig.engine.stop() }
    rig.stall(0.15)
    try rig.play(1)
    Thread.sleep(forTimeInterval: 0.08)
    try rig.play(1)
    rig.settle()
    #expect(rig.trace.steps == [.stop, .schedule, .start, .schedule])
}

@MainActor
@Test("an engine stop while a one-shot waits drops it, and the node starts again later")
func engineStopWhileAStartWaits() throws {
    let rig = try Rig(poolSize: 1)
    defer { rig.engine.stop() }
    // The queue stays held until the engine has stopped, however long the engine takes to start.
    let gate = rig.hold()
    try rig.play(1)
    rig.engine.stop()
    gate.signal()
    rig.settle()
    #expect(rig.trace.steps == [.drop])
    try rig.play(1)
    rig.settle()
    #expect(rig.trace.steps.suffix(3) == [.stop, .schedule, .start])
    #expect(rig.player.oneShotNodes(on: .sfx).first?.isPlaying == true)
}

@MainActor
@Test("after a configuration change the next one-shot starts its node again")
func configurationChangeRestartsPoolNodes() async throws {
    let rig = try Rig(poolSize: 1)
    defer { rig.engine.stop() }
    try rig.play(1)
    rig.settle()
    try await Task.sleep(for: .milliseconds(80))
    await changeConfiguration(of: rig.engine)
    try rig.play(1)
    rig.settle()
    #expect(rig.trace.steps.suffix(3) == [.stop, .schedule, .start])
}

@MainActor
@Test("scenario: a restart drops cues queued before it")
func restartDropsQueuedOneShots() async throws {
    let rig = try Rig(poolSize: 1)
    defer { rig.engine.stop() }
    let gate = rig.hold()
    try rig.play(2)
    await changeConfiguration(of: rig.engine)
    gate.signal()
    rig.settle()
    #expect(rig.trace.steps == [.drop, .drop])
}

@MainActor
@Test("scenario: a waiting cue holds back the same cue")
func waitingCueHoldsBackTheSameCue() throws {
    let rig = try Rig(poolSize: 8)
    defer { rig.engine.stop() }
    let gate = rig.hold()
    try rig.play(3, event: "carrierArrived")
    gate.signal()
    rig.settle()
    #expect(rig.trace.steps == [.stop, .schedule, .start])
}

@MainActor
@Test("scenario: a busy node takes the next one-shot without a restart")
func busyRunningNodeIsNotRestarted() throws {
    let rig = try Rig(poolSize: 1)
    defer { rig.engine.stop() }
    try rig.play(1)
    rig.settle()
    // The blip is still playing: the next one cuts it off on the running node.
    try rig.play(1)
    rig.settle()
    #expect(rig.trace.steps == [.stop, .schedule, .start, .schedule])
}
