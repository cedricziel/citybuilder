import AVFoundation
import CityCore
import Foundation
import Testing
@testable import CityAudio

// Spec `audio-playback`: "Stereo loops are placed by the game", "Loops of one sound start apart"
// and "The placement sound is loaded ahead". Nothing here is audible: files are silent or rendered offline.

/// A bundle holding one silent stereo file, `stereo.caf`, and one mono, `mono.caf`.
private func silentBundle() throws -> Bundle {
    let folder = URL.temporaryDirectory.appending(path: "stereo-loops-\(UUID().uuidString).bundle")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    for (name, channels) in [("stereo", 2), ("mono", 1)] {
        let format = try #require(
            AVAudioFormat(standardFormatWithSampleRate: 48000, channels: AVAudioChannelCount(channels))
        )
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 4800))
        buffer.frameLength = 4800
        let file = try AVAudioFile(forWriting: folder.appending(path: "\(name).caf"), settings: format.settings)
        try file.write(from: buffer)
    }
    return try #require(Bundle(url: folder))
}

private func loop(_ file: String, entity: UInt32, x: Int = 0) -> DispatchedCue {
    DispatchedCue(
        cue: Bindings.Cue(file: file, bus: .loop, volume: 1, loop: true),
        position: TileCoordinate(x: x, y: 0),
        entity: EntityID(raw: entity)
    )
}

@MainActor
private final class Voice: LoopVoice {
    let phase: Double
    private(set) var gain: Float = 1
    private(set) var pan: Float = 0

    init(phase: Double) {
        self.phase = phase
    }

    func start() {}
    func stop() {}
    func setGain(_ gain: Float) {
        self.gain = gain
    }

    func setPan(_ pan: Float) {
        self.pan = pan
    }
}

/// A mixer over recording voices.
@MainActor
private final class Town {
    var voices: [UInt32: Voice] = [:]
    lazy var mixer = EntityLoopMixer { [unowned self] cue, phase in
        let voice = Voice(phase: phase)
        voices[cue.entity?.raw ?? 0] = voice
        return voice
    }
}

@MainActor
@Test("scenario: a stereo workshop fades and leans with its place")
func stereoWorkshopFadesAndLeansWithItsPlace() throws {
    let town = Town()
    town.mixer.setView(wideViewOn(TileCoordinate(x: 0, y: 0)))
    town.mixer.want(loop("stereo.caf", entity: 1, x: 10))
    let east = try #require(town.voices[1])
    #expect(east.gain < 0.9)
    #expect(east.pan > 0.2)
    town.mixer.setView(wideViewOn(TileCoordinate(x: 20, y: 0)))
    #expect(east.pan < -0.2)
    town.mixer.setView(wideViewOn(TileCoordinate(x: 10, y: 0)))
    #expect(east.gain == 1)
    #expect(east.pan == 0)
}

@MainActor
@Test("scenario: two workshops of one kind start apart")
func workshopsOfOneKindStartApart() throws {
    let town = Town()
    town.mixer.want(loop("a.caf", entity: 1))
    town.mixer.want(loop("a.caf", entity: 2))
    town.mixer.want(loop("b.caf", entity: 3))
    let phases = try [1, 2, 3].map { try #require(town.voices[$0]).phase }
    #expect(abs(phases[0] - phases[1]) > 0.25)
    #expect(phases[2] == phases[0], "another sound has its own places")
    town.mixer.stop(EntityID(raw: 1))
    town.mixer.want(loop("a.caf", entity: 4))
    #expect(town.voices[4]?.phase == phases[0], "a freed place is taken again")
}

@Test("a loop's start follows the clock, shifted by its phase")
func startFrameFollowsTheClock() {
    // A 24 s loop, a quarter in, 30 s after the clock began: 12 s into the file.
    #expect(LoopPhase.startFrame(phase: 0.25, uptime: 30, frames: 1_152_000, sampleRate: 48000) == 576_000)
    #expect(LoopPhase.startFrame(phase: 0, uptime: 48, frames: 1_152_000, sampleRate: 48000) == 0)
}

@MainActor
@Test("a voice starts partway into its loop")
func voiceStartsPartwayIntoItsLoop() throws {
    let engine = AudioEngine(spatialEnabled: false)
    let audio = engine.underlyingEngine
    let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2))
    try audio.enableManualRenderingMode(.offline, format: format, maximumFrameCount: 4096)
    // Silent for the first half, at 0.5 for the second.
    let url = URL.temporaryDirectory.appending(path: "halves-\(UUID().uuidString).caf")
    let tone = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 44100))
    tone.frameLength = 44100
    let samples = try #require(tone.floatChannelData)
    for side in 0 ..< 2 {
        for frame in 22050 ..< 44100 {
            samples[side][frame] = 0.5
        }
    }
    try AVAudioFile(forWriting: url, settings: format.settings).write(from: tone)
    let node = AVAudioPlayerNode()
    audio.attach(node)
    audio.connect(node, to: engine.bus(.loop), format: format)
    try engine.start()
    defer { engine.stop() }
    let file = try AVAudioFile(forReading: url)
    let voice = PlayerVoice(node: node, file: file, engine: engine, volume: 1) { 22050 }
    voice.start(fade: 0)
    engine.nodes.queue.sync {}
    let rendered = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 4096))
    // On a busy machine the first render can come before the file is read. Four buffers end before
    // the silent half of the next copy, so a voice that starts at the top still reads nothing.
    var read: [Float] = []
    for _ in 0 ..< 4 where !read.contains(where: { abs($0 - 0.5) < 0.01 }) {
        _ = try audio.renderOffline(4096, to: rendered)
        try read.append(#require(rendered.floatChannelData)[0][2000])
        Thread.sleep(forTimeInterval: 0.02)
    }
    #expect(read.contains { abs($0 - 0.5) < 0.01 }, "\(read)")
}

@Test("scenario: a stereo loop plays at the level of a mono one")
func stereoLoopPlaysAtTheLevelOfAMonoOne() {
    // The mixer spreads a mono source over both sides at 3 dB down.
    #expect(abs(LoopMix.trim(channels: 2) - 0.7071) < 0.001)
    #expect(LoopMix.trim(channels: 1) == 1)
}

@Test("a building set down is a short cue")
func buildingSetDownIsAShortCue() {
    #expect(!OneShotPool.slot(seconds: 1.9, now: 10).isLong)
    #expect(OneShotPool.slot(seconds: 2.2, now: 10).isLong)
}

@MainActor
@Test("scenario: a preloaded one-shot is read before its first cue")
func preloadedOneShotIsReadAhead() async throws {
    let player = try EngineCuePlayer(engine: AudioEngine(), bundle: silentBundle(), oneShotPoolSize: 0)
    #expect(!player.isBuffered("stereo.caf"))
    await player.preload(["stereo.caf", "missing.caf"]).value
    #expect(player.isBuffered("stereo.caf"))
    #expect(!player.isBuffered("missing.caf"))
}
