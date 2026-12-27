import AVFoundation
import Foundation
import Testing
@testable import CityAudio

// Spec `audio-playback`: "Silent while the app is out of sight" and "A paused game quietens its work".
// Nothing here is heard: the only buffers that play are silent.

/// A node on the music bus with a second of silence queued, not yet started.
@MainActor
private func silentNode(on engine: AudioEngine) throws -> AVAudioPlayerNode {
    let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1))
    let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 44100))
    buffer.frameLength = 44100
    let node = AVAudioPlayerNode()
    engine.underlyingEngine.attach(node)
    engine.underlyingEngine.connect(node, to: engine.bus(.music), format: format)
    node.scheduleBuffer(buffer, at: nil)
    return node
}

@MainActor
private func run(_ glide: GainGlide, seconds: Double) {
    for _ in 0 ..< Int((seconds / 0.025).rounded()) {
        glide.tick(dt: 0.025)
    }
}

@MainActor
@Test("scenario: the background stops the engine")
func backgroundStopsTheEngine() throws {
    let engine = AudioEngine()
    try engine.start()
    let quiet = QuietWhenAway(engine: engine)
    quiet.setInSight(false)
    #expect(!engine.isRunning)
    #expect(!engine.underlyingEngine.isRunning)
    // A cue, or an interruption ending, asks for the engine while the app is away.
    try engine.start()
    engine.restartAfterConfigurationChange()
    #expect(!engine.underlyingEngine.isRunning)
}

@MainActor
@Test("scenario: sound returns with a short fade")
func soundReturnsWithAShortFade() throws {
    let engine = AudioEngine()
    defer { engine.stop() }
    try engine.start()
    let quiet = QuietWhenAway(engine: engine)
    quiet.setInSight(false)
    quiet.setInSight(true)
    #expect(engine.isRunning)
    #expect(engine.underlyingEngine.mainMixerNode.outputVolume == 0)
    run(quiet.returnFade, seconds: 0.25)
    #expect(abs(engine.underlyingEngine.mainMixerNode.outputVolume - 0.5) < 0.01)
    run(quiet.returnFade, seconds: 0.25)
    #expect(engine.underlyingEngine.mainMixerNode.outputVolume == 1)
}

@MainActor
@Test("scenario: an engine that was off stays off on return")
func engineThatWasOffStaysOff() {
    let engine = AudioEngine()
    let quiet = QuietWhenAway(engine: engine)
    quiet.setInSight(false)
    quiet.setInSight(true)
    #expect(!engine.isRunning)
}

@MainActor
@Test("scenario: an interruption while away leaves the engine to the return")
func interruptionWhileAway() throws {
    let engine = AudioEngine()
    defer { engine.stop() }
    try engine.start()
    let quiet = QuietWhenAway(engine: engine)
    quiet.setInSight(false)
    // A call begins and ends.
    engine.stop()
    try engine.start()
    #expect(!engine.underlyingEngine.isRunning)
    quiet.setInSight(true)
    #expect(engine.underlyingEngine.isRunning)
}

@MainActor
@Test("scenario: a loop that joins while away plays on return")
func loopJoiningWhileAwayPlaysOnReturn() throws {
    let engine = AudioEngine()
    defer { engine.stop() }
    try engine.start()
    let quiet = QuietWhenAway(engine: engine)
    quiet.setInSight(false)
    let node = try silentNode(on: engine)
    engine.nodes.play(node)
    engine.nodes.queue.sync {}
    #expect(!node.isPlaying)
    quiet.setInSight(true)
    engine.nodes.queue.sync {}
    #expect(node.isPlaying)
}

@MainActor
@Test("scenario: a paused game fades its workshops out and back")
func pausedGameFadesItsWorkshops() {
    let engine = AudioEngine(spatialEnabled: false)
    engine.setVolume(0.8, on: .loop)
    engine.setVolume(0.6, on: .music)
    engine.setVolume(0.4, on: .ambient)
    let quiet = QuietWhenAway(engine: engine)
    quiet.setGamePaused(true)
    run(quiet.workFade, seconds: 0.25)
    #expect(abs(engine.bus(.loop).outputVolume - 0.4) < 0.01)
    run(quiet.workFade, seconds: 0.25)
    #expect(engine.bus(.loop).outputVolume == 0)
    // Music and nature play on.
    #expect(engine.bus(.music).outputVolume == 0.6)
    #expect(engine.bus(.ambient).outputVolume == 0.4)
    quiet.setGamePaused(false)
    run(quiet.workFade, seconds: 0.5)
    #expect(engine.bus(.loop).outputVolume == 0.8)
}

@MainActor
@Test("scenario: the player's volume and mute win over a fade")
func playersSettingsWin() {
    let engine = AudioEngine()
    let quiet = QuietWhenAway(engine: engine)
    quiet.setGamePaused(true)
    run(quiet.workFade, seconds: 0.5)
    engine.setVolume(0.3, on: .loop)
    #expect(engine.environmentNode?.volume == 0)
    engine.isMuted = true
    quiet.setGamePaused(false)
    run(quiet.workFade, seconds: 0.5)
    #expect(engine.environmentNode?.volume == 0)
    engine.isMuted = false
    #expect(engine.environmentNode?.volume == 0.3)
}

@Test("scenario: a Mac window behind others keeps its sound")
func macWindowSight() {
    let shown = QuietWhenAway.Window(isVisible: true, isMiniaturized: false)
    let minimised = QuietWhenAway.Window(isVisible: false, isMiniaturized: true)
    // Covered or not in front: still on screen.
    #expect(QuietWhenAway.isInSight(appHidden: false, windows: [shown]))
    #expect(!QuietWhenAway.isInSight(appHidden: true, windows: [shown]))
    #expect(!QuietWhenAway.isInSight(appHidden: false, windows: [minimised]))
    #expect(!QuietWhenAway.isInSight(appHidden: false, windows: []))
}
