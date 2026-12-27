import AVFoundation
import Testing
@testable import CityAudio

// Workshops of one sound play one cached `AVAudioFile` on several player nodes, from different
// frames. An `AVAudioFile` has one read position, so this renders them offline and checks that
// each still hears its own.

private let fileFrames = 132_300
/// Past the first wrap of both voices and into the second copy, within what a voice queues ahead.
private let renderFrames = 220_500

/// Three seconds of stereo noise in IMA4, as the game's loops are stored: no two stretches alike.
private func noiseFile() throws -> URL {
    let url = URL.temporaryDirectory.appending(path: "noise-\(UUID().uuidString).caf")
    let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2))
    let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(fileFrames)))
    buffer.frameLength = buffer.frameCapacity
    let samples = try #require(buffer.floatChannelData)
    var state: UInt32 = 1
    for side in 0 ..< 2 {
        for frame in 0 ..< fileFrames {
            state = state &* 1_664_525 &+ 1_013_904_223
            samples[side][frame] = Float(state >> 16) / 65536 * 0.4 - 0.2
        }
    }
    let settings: [String: Any] = [
        AVFormatIDKey: kAudioFormatAppleIMA4, AVSampleRateKey: 44100, AVNumberOfChannelsKey: 2
    ]
    try AVAudioFile(forWriting: url, settings: settings).write(from: buffer)
    return url
}

/// The left channel of voices reading `files`, each from its start frame, rendered offline.
@MainActor
private func render(_ voices: [(file: AVAudioFile, from: AVAudioFramePosition)]) throws -> [Float] {
    let engine = AudioEngine(spatialEnabled: false)
    let audio = engine.underlyingEngine
    let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2))
    try audio.enableManualRenderingMode(.offline, format: format, maximumFrameCount: 4096)
    let players = voices.map { voice in
        let node = AVAudioPlayerNode()
        audio.attach(node)
        audio.connect(node, to: engine.bus(.loop), format: voice.file.processingFormat)
        return PlayerVoice(node: node, file: voice.file, engine: engine, volume: 1) { voice.from }
    }
    try engine.start()
    defer { engine.stop() }
    players.forEach { $0.start(fade: 0) }
    engine.nodes.queue.sync {}
    // The mix is compared sample for sample from the first frame, so every file is given time to be
    // read before the first render.
    Thread.sleep(forTimeInterval: 0.1)
    let chunk = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 4096))
    var out: [Float] = []
    while out.count < renderFrames {
        _ = try audio.renderOffline(4096, to: chunk)
        let channels = try #require(chunk.floatChannelData)
        out += UnsafeBufferPointer(start: channels[0], count: Int(chunk.frameLength))
    }
    return out
}

@MainActor
@Test("two voices of one file at different phases each play their own part")
func voicesOfOneFileDoNotDisturbEachOther() throws {
    let url = try noiseFile()
    let starts: [AVAudioFramePosition] = [17, 81771]
    let solos = try starts.map { try render([(AVAudioFile(forReading: url), $0)]) }
    let shared = try AVAudioFile(forReading: url)
    let mixed = try render(starts.map { (shared, $0) })
    let worst = mixed.indices.map { abs(mixed[$0] - solos[0][$0] - solos[1][$0]) }.max() ?? 1
    #expect(worst < 0.001)
    // The solos are loud and unlike each other, so the sum can only match if both are right.
    #expect(solos[0][150_000 ..< 160_000] != solos[1][150_000 ..< 160_000])
    #expect((solos[0].map(abs).max() ?? 0) > 0.1)
}
