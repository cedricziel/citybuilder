import AVFoundation
import CityCore
import Foundation
import Testing
@testable import CityAudio

// Spec `audio-playback`: "Loops sound from their side of the screen". The map is isometric: a
// tile's side on screen is column minus row, as `IsoMath.screenPoint` draws it.

/// A tile five steps from the view's middle on each axis, and the side of the screen it is drawn on.
private struct Place {
    let name: String
    let tile: TileCoordinate
    let side: Float
}

private let places = [
    Place(name: "up the screen", tile: TileCoordinate(x: -5, y: -5), side: 0),
    Place(name: "down the screen", tile: TileCoordinate(x: 5, y: 5), side: 0),
    Place(name: "screen right", tile: TileCoordinate(x: 5, y: -5), side: 1),
    Place(name: "screen left", tile: TileCoordinate(x: -5, y: 5), side: -1)
]

/// How loud each ear gets a loop of `channels` panned for `tile`, rendered offline.
@MainActor
private func ears(at tile: TileCoordinate, channels: Int, spatial: Bool = true) throws -> (left: Float, right: Float) {
    let engine = AudioEngine(spatialEnabled: spatial)
    let audio = engine.underlyingEngine
    let output = try #require(AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2))
    let format = try #require(
        AVAudioFormat(standardFormatWithSampleRate: 44100, channels: AVAudioChannelCount(channels))
    )
    try audio.enableManualRenderingMode(.offline, format: output, maximumFrameCount: 4096)
    let url = URL.temporaryDirectory.appending(path: "side-\(UUID().uuidString).caf")
    let tone = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 44100))
    tone.frameLength = 44100
    let samples = try #require(tone.floatChannelData)
    for channel in 0 ..< channels {
        for frame in 0 ..< 44100 {
            samples[channel][frame] = 0.5 * sin(Float(frame) * 2 * .pi * 440 / 44100)
        }
    }
    try AVAudioFile(forWriting: url, settings: format.settings).write(from: tone)
    let node = AVAudioPlayerNode()
    audio.attach(node)
    audio.connect(node, to: engine.bus(.loop), format: format)
    try engine.start()
    defer { engine.stop() }
    let voice = try PlayerVoice(node: node, file: AVAudioFile(forReading: url), engine: engine, volume: 1)
    voice.setPan(ScreenRule.hear(tile, in: viewOn(TileCoordinate(x: 0, y: 0))).pan)
    voice.start(fade: 0)
    engine.nodes.queue.sync {}
    let rendered = try #require(AVAudioPCMBuffer(pcmFormat: output, frameCapacity: 4096))
    var peaks: (left: Float, right: Float) = (0, 0)
    for _ in 0 ..< 3 {
        _ = try audio.renderOffline(4096, to: rendered)
        let channels = try #require(rendered.floatChannelData)
        for frame in 0 ..< Int(rendered.frameLength) {
            peaks = (max(peaks.left, abs(channels[0][frame])), max(peaks.right, abs(channels[1][frame])))
        }
    }
    return peaks
}

/// -1 all left, 0 centred, 1 all right.
private func balance(_ heard: (left: Float, right: Float)) -> Float {
    (heard.right - heard.left) / (heard.right + heard.left)
}

@MainActor
private func expectSides(channels: Int) throws {
    for place in places {
        let heard = try ears(at: place.tile, channels: channels)
        #expect(min(max(heard.left, heard.right), 1) > 0.01, "\(place.name) is heard")
        if place.side == 0 {
            #expect(abs(balance(heard)) < 0.01, "\(place.name): \(heard)")
        } else {
            // Well over to its side, never out of the other ear.
            #expect(balance(heard) * place.side > 0.3, "\(place.name): \(heard)")
            #expect(min(heard.left, heard.right) > 0.01, "\(place.name): \(heard)")
        }
    }
}

@MainActor
@Test("scenario: a mono loop sounds from its side of the screen")
func monoLoopSoundsFromItsSideOfTheScreen() throws {
    try expectSides(channels: 1)
}

@MainActor
@Test("scenario: a stereo loop leans to its side of the screen")
func stereoLoopLeansToItsSideOfTheScreen() throws {
    try expectSides(channels: 2)
}

@MainActor
@Test("scenario: with spatial audio off a loop stays in the middle")
func spatialAudioOffStaysInTheMiddle() throws {
    let heard = try ears(at: TileCoordinate(x: 5, y: -5), channels: 1, spatial: false)
    #expect(abs(balance(heard)) < 0.01, "\(heard)")
}
