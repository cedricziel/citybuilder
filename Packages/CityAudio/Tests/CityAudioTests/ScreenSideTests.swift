import AVFoundation
import CityCore
import Testing
@testable import CityAudio

// Spec `audio-playback`: "Loops sound from their side of the screen". The map is isometric: a
// tile's side on screen is column minus row, as `IsoMath.screenPoint` draws it.

/// A tile five steps from the origin on each axis, and the side of the screen it is drawn on.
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

@Test("scenario: a stereo loop leans to its side of the screen")
func stereoLoopLeansToItsSideOfTheScreen() {
    for place in places {
        let pan = LoopMix.pan(from: TileCoordinate(x: 0, y: 0), to: place.tile)
        #expect(abs(pan - 0.6 * place.side) < 0.001, "\(place.name)")
    }
}

/// How loud each ear gets a mono loop at `tile`, heard from the origin, rendered offline.
@MainActor
private func ears(at tile: TileCoordinate) throws -> (left: Float, right: Float) {
    let engine = AudioEngine()
    let audio = engine.underlyingEngine
    let output = try #require(AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2))
    let mono = try #require(AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1))
    try audio.enableManualRenderingMode(.offline, format: output, maximumFrameCount: 4096)
    let tone = try #require(AVAudioPCMBuffer(pcmFormat: mono, frameCapacity: 44100))
    tone.frameLength = 44100
    let samples = try #require(tone.floatChannelData)
    for frame in 0 ..< 44100 {
        samples[0][frame] = 0.5 * sin(Float(frame) * 2 * .pi * 440 / 44100)
    }
    let player = AVAudioPlayerNode()
    audio.attach(player)
    try audio.connect(player, to: #require(engine.environmentNode), format: mono)
    let cue = Bindings.Cue(file: "a.caf", bus: .loop, loop: true)
    let routing = EngineCuePlayer.loopRouting(
        for: DispatchedCue(cue: cue, position: tile), environmentAvailable: true
    )
    player.position = try #require(routing.position)
    try engine.start()
    defer { engine.stop() }
    player.scheduleBuffer(tone, at: nil)
    player.play()
    let rendered = try #require(AVAudioPCMBuffer(pcmFormat: output, frameCapacity: 4096))
    var peaks: (left: Float, right: Float) = (0, 0)
    for _ in 0 ..< 5 {
        _ = try audio.renderOffline(4096, to: rendered)
        let channels = try #require(rendered.floatChannelData)
        for frame in 0 ..< Int(rendered.frameLength) {
            peaks = (max(peaks.left, abs(channels[0][frame])), max(peaks.right, abs(channels[1][frame])))
        }
    }
    return peaks
}

@MainActor
@Test("scenario: a mono loop sounds from its side of the screen")
func monoLoopSoundsFromItsSideOfTheScreen() throws {
    for place in places {
        let heard = try ears(at: place.tile)
        #expect(max(heard.left, heard.right) > 0.01, "\(place.name) is heard")
        // -1 all left, 0 centred, 1 all right.
        let balance = (heard.right - heard.left) / (heard.right + heard.left)
        #expect(abs(balance - place.side) < 0.1, "\(place.name): \(heard)")
    }
}
