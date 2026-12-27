import AVFoundation
import CityCore
import Foundation
import Testing
@testable import CityAudio

// Spec `audio-playback`: "A missing connection never stops the app". A player started with no way
// to the output throws, which ends the test run. Nothing here is audible: everything is rendered
// offline.

private let rate = 44100.0

/// A tone per file, so each sound can be found in the mix. Stereo files are named so.
private let tones: [String: Double] = [
    "mono-a.caf": 500, "mono-b.caf": 900, "stereo-a.caf": 1300, "stereo-b.caf": 1700, "stereo-port.caf": 2100
]

private func bundleOfTones() throws -> Bundle {
    let folder = URL.temporaryDirectory.appending(path: "connected-\(UUID().uuidString).bundle")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    for (name, hertz) in tones {
        let channels: AVAudioChannelCount = name.hasPrefix("stereo") ? 2 : 1
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: rate, channels: channels))
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(rate)))
        buffer.frameLength = buffer.frameCapacity
        let samples = try #require(buffer.floatChannelData)
        for side in 0 ..< Int(channels) {
            for frame in 0 ..< Int(rate) {
                samples[side][frame] = Float(0.2 * sin(2 * Double.pi * hertz * Double(frame) / rate))
            }
        }
        try AVAudioFile(forWriting: folder.appending(path: name), settings: format.settings).write(from: buffer)
    }
    return try #require(Bundle(url: folder))
}

/// How much of `hertz` the samples hold: the amplitude of that one tone.
private func level(of hertz: Double, in samples: UnsafeMutablePointer<Float>, count: Int) -> Double {
    var sine = 0.0
    var cosine = 0.0
    for frame in 0 ..< count {
        let angle = 2 * Double.pi * hertz * Double(frame) / rate
        sine += Double(samples[frame]) * sin(angle)
        cosine += Double(samples[frame]) * cos(angle)
    }
    return 2 * (sine * sine + cosine * cosine).squareRoot() / Double(count)
}

@MainActor
private final class Rig {
    let engine = AudioEngine()
    let player: EngineCuePlayer

    init() throws {
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: rate, channels: 2))
        try engine.underlyingEngine.enableManualRenderingMode(.offline, format: format, maximumFrameCount: 4096)
        player = try EngineCuePlayer(engine: engine, bundle: bundleOfTones())
    }

    func play(_ file: String, entity: UInt32) {
        var cue = DispatchedCue(
            cue: Bindings.Cue(file: file, bus: file.hasSuffix("port.caf") ? .ambient : .loop, volume: 1, loop: true),
            entity: file.hasSuffix("port.caf") ? nil : EntityID(raw: entity)
        )
        cue.isWork = file.hasSuffix("port.caf")
        player.play(cue)
    }

    @discardableResult
    func render() throws -> AVAudioPCMBuffer {
        engine.nodes.settle()
        let out = try #require(AVAudioPCMBuffer(pcmFormat: engine.underlyingEngine.manualRenderingFormat, frameCapacity: 4096))
        #expect(try engine.underlyingEngine.renderOffline(4096, to: out) == .success)
        return out
    }

    /// The files whose tones aren't in the output, once the loops have had time to fade in.
    func unheard(_ files: [String]) async throws -> [String] {
        var missing = files
        for _ in 0 ..< 200 where !missing.isEmpty {
            try await Task.sleep(for: .seconds(0.02))
            let out = try render()
            let samples = try #require(out.floatChannelData?[0])
            missing = try missing.filter {
                try level(of: #require(tones[$0]), in: samples, count: Int(out.frameLength)) < 0.02
            }
        }
        return missing
    }
}

enum StartOrder: CaseIterable {
    case monoFirst, stereoFirst

    var files: [String] {
        let mono = ["mono-a.caf", "mono-b.caf"]
        let stereo = ["stereo-a.caf", "stereo-b.caf", "stereo-port.caf"]
        return self == .monoFirst ? mono + stereo : stereo + mono
    }
}

@MainActor
@Test("scenario: mono and stereo loops are all heard", arguments: StartOrder.allCases)
func mixedLoopsAreAllHeard(order: StartOrder) async throws {
    let rig = try Rig()
    defer { rig.engine.stop() }
    try rig.engine.start()
    for _ in 0 ..< 4 {
        try rig.render()
    }
    for (index, file) in order.files.enumerated() {
        rig.play(file, entity: UInt32(index + 1))
    }
    #expect(try await rig.unheard(order.files) == [])

    rig.engine.stop()
    try rig.engine.start()
    #expect(try await rig.unheard(order.files) == [], "after a restart")
}

@MainActor
@Test(
    "scenario: a sound whose way was lost is wired again",
    arguments: ["mono-a.caf", "stereo-a.caf", "stereo-port.caf"]
)
func loopWithALostWayIsWiredAgain(file: String) async throws {
    let rig = try Rig()
    defer { rig.engine.stop() }
    try rig.engine.start()
    let bus: AudioBus = file.hasSuffix("port.caf") ? .ambient : .loop
    rig.engine.underlyingEngine.disconnectNodeOutput(rig.engine.bus(bus))

    rig.play(file, entity: 1)

    #expect(try await rig.unheard([file]) == [])
}

@MainActor
@Test("a music track whose way was lost is wired again")
func musicWithALostWayIsWiredAgain() async throws {
    let rig = try Rig()
    defer { rig.engine.stop() }
    try rig.engine.start()
    rig.engine.underlyingEngine.disconnectNodeOutput(rig.engine.bus(.music))

    rig.player.playMusic("stereo-a.caf", fade: 0, loops: true)

    #expect(try await rig.unheard(["stereo-a.caf"]) == [])
}

@MainActor
@Test("an effect whose way was lost is wired again")
func effectWithALostWayIsWiredAgain() async throws {
    let rig = try Rig()
    defer { rig.engine.stop() }
    try rig.engine.start()
    rig.engine.underlyingEngine.disconnectNodeOutput(rig.engine.bus(.sfx))

    rig.player.play(DispatchedCue(cue: Bindings.Cue(file: "stereo-b.caf", bus: .sfx)))

    #expect(try await rig.unheard(["stereo-b.caf"]) == [])
}

@MainActor
@Test("a player that was never wired is left out")
func unwiredPlayerIsLeftOut() {
    let engine = AudioEngine()
    let node = AVAudioPlayerNode()
    engine.underlyingEngine.attach(node)
    let boxed = AudioNodeQueue.Box(node)
    let nodes = engine.nodes

    #expect(!nodes.queue.sync { nodes.connect(boxed.value) })
}
