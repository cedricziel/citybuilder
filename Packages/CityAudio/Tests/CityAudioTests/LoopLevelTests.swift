import AVFoundation
import CityCore
import Foundation
import Testing
@testable import CityAudio

// Spec `audio-playback`: "A busy town stays under the music". Levels are sums of power of the
// shipped files at their bound volumes, as heard with every loop next to the listener.

private let audioDir = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent().deletingLastPathComponent()
    .appendingPathComponent("Resources/Audio")

private func shippedBindings() throws -> Bindings {
    let manifest = try Manifest.load(from: Data(contentsOf: audioDir.appendingPathComponent("manifest.json")))
    return try Bindings.load(from: Data(contentsOf: audioDir.appendingPathComponent("bindings.json")), manifest: manifest)
}

/// The mean square of every sample of `path`.
private func power(of path: String) throws -> Double {
    let file = try AVAudioFile(forReading: audioDir.appendingPathComponent(path))
    let frames = AVAudioFrameCount(file.length)
    let buffer = try #require(AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: frames))
    try file.read(into: buffer)
    let channels = try #require(buffer.floatChannelData)
    var sum = 0.0
    for channel in 0 ..< Int(file.processingFormat.channelCount) {
        for frame in 0 ..< Int(buffer.frameLength) {
            sum += Double(channels[channel][frame]) * Double(channels[channel][frame])
        }
    }
    return sum / Double(Int(buffer.frameLength) * Int(file.processingFormat.channelCount))
}

private func decibels(_ power: Double) -> Double {
    10 * log10(power)
}

@MainActor
private final class GainVoice: LoopVoice {
    private(set) var gain: Float = 1
    func start() {}
    func stop() {}
    func setGain(_ gain: Float) {
        self.gain = gain
    }
}

/// A mixer with the listener at the origin and recording voices.
@MainActor
private final class Town {
    let mixer: EntityLoopMixer
    private var cues: [EntityID: Bindings.Cue] = [:]

    init(arrival: @escaping (Double) -> Double = { _ in 1 }) {
        mixer = EntityLoopMixer(perSound: 2, arrival: arrival) { _, _ in GainVoice() }
        mixer.setListener(TileCoordinate(x: 0, y: 0))
    }

    func build(_ cue: Bindings.Cue, _ raw: UInt32, at x: Int = 1) {
        cues[EntityID(raw: raw)] = cue
        mixer.want(DispatchedCue(cue: cue, position: TileCoordinate(x: x, y: 0), entity: EntityID(raw: raw)))
    }

    func demolish(_ raw: UInt32) {
        mixer.stop(EntityID(raw: raw))
    }

    func gain(_ raw: UInt32) -> Float? {
        (mixer.voices[EntityID(raw: raw)] as? GainVoice)?.gain
    }

    var playing: Int {
        mixer.voices.count
    }

    /// The loops added up, in decibels.
    func level() throws -> Double {
        var sum = 0.0
        for (entity, voice) in mixer.voices {
            let cue = try #require(cues[entity])
            let amplitude = Double((cue.volume ?? 1) * ((voice as? GainVoice)?.gain ?? 1))
            sum += try power(of: cue.file) * amplitude * amplitude
        }
        return decibels(sum)
    }
}

/// The shipped workshop loops, loudest first.
private func shippedLoops() throws -> [Bindings.Cue] {
    let cues = try shippedBindings().bindings["productionResumed"] ?? []
    let byFile = Dictionary(cues.filter { $0.loop == true }.map { ($0.file, $0) }) { first, _ in first }
    var levels: [String: Double] = [:]
    for cue in byFile.values {
        let volume = Double(cue.volume ?? 1)
        levels[cue.file] = try power(of: cue.file) * volume * volume
    }
    return byFile.values.sorted { first, second in
        let (one, other) = (levels[first.file] ?? 0, levels[second.file] ?? 0)
        return one == other ? first.file < second.file : one > other
    }
}

/// The loudest the music can be asked to cover: the quietest of its tracks.
private func quietestMusic() throws -> Double {
    let music = try #require(shippedBindings().music)
    let tracks = try ([music.title].compactMap(\.self) + music.tracks).map { try decibels(power(of: $0.file)) }
    return try #require(tracks.min())
}

/// A town of the `count` loudest loops it can play at once: two of each sound.
@MainActor
private func busyTown(_ count: Int) throws -> Town {
    let loops = try shippedLoops()
    let town = Town()
    for index in 0 ..< count {
        town.build(loops[index / 2], UInt32(index + 1))
    }
    return town
}

@MainActor
@Test("scenario: eight loops close together stay under the music")
func eightLoopsStayUnderTheMusic() throws {
    let town = try busyTown(8)
    #expect(town.playing == 8)
    let level = try town.level()
    let music = try quietestMusic()
    #expect(level <= music - 1.5, "eight loops \(level) dB, music \(music) dB")
}

@MainActor
@Test("scenario: one workshop alone plays at its own volume")
func oneWorkshopAlonePlaysAtItsOwnVolume() throws {
    for cue in try shippedLoops() {
        let town = Town()
        town.build(cue, 1)
        #expect(town.gain(1) == 1, "\(cue.file)")
    }
}

@MainActor
@Test("scenario: more workshops sound busier, by less each time")
func moreWorkshopsSoundBusier() throws {
    let one = try busyTown(1).level()
    let four = try busyTown(4).level()
    let eight = try busyTown(8).level()
    #expect(one < four)
    #expect(four < eight)
    #expect(abs(eight - one - 3) < 0.1, "one \(one), four \(four), eight \(eight) dB")
}

@MainActor
@Test("scenario: a loop that leaves gives the others their level back")
func aLoopThatLeavesGivesTheOthersTheirLevelBack() throws {
    let loops = try shippedLoops()
    let town = Town()
    town.build(loops[0], 1)
    town.build(loops[1], 2)
    let both = try #require(town.gain(1))
    #expect(both < 1)
    #expect(town.gain(2) == both)
    town.demolish(2)
    #expect(town.gain(1) == 1)
}

@MainActor
@Test("scenario: distant workshops barely turn down a near one")
func distantWorkshopsBarelyTurnDownANearOne() {
    let town = Town { LoopMix.arrival(tiles: $0, reference: 4, max: 32, rolloff: 1) }
    town.build(Bindings.Cue(file: "loop/near.caf", bus: .loop, loop: true), 1)
    for raw: UInt32 in 2 ... 8 {
        town.build(Bindings.Cue(file: "loop/far-\(raw).caf", bus: .loop, loop: true), raw, at: 40)
    }
    #expect(town.playing == 8)
    #expect((town.gain(1) ?? 0) > 0.95)
}

@Test("a loop arrives whole within the reference distance and fades beyond it")
func arrivalFallsWithDistance() {
    func arrival(_ tiles: Double) -> Double {
        LoopMix.arrival(tiles: tiles, reference: 4, max: 32, rolloff: 1)
    }
    #expect(arrival(0) == 1)
    #expect(arrival(4) == 1)
    #expect(arrival(8) == 0.5)
    #expect(arrival(32) == 0.125)
    #expect(arrival(200) == 0.125)
}
