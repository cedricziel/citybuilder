import AVFoundation
import CityCore
import Foundation
import Testing
@testable import CityAudio

// Spec `audio-playback`: the limits that keep a busy town calm.

private let audioDir = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent().deletingLastPathComponent()
    .appendingPathComponent("Resources/Audio")

private func shipped() throws -> Bindings {
    let manifest = try Manifest.load(from: Data(contentsOf: audioDir.appendingPathComponent("manifest.json")))
    return try Bindings.load(from: Data(contentsOf: audioDir.appendingPathComponent("bindings.json")), manifest: manifest)
}

/// Starts admitted for `key` when one is asked for every `interval` seconds for `seconds`.
private func starts(of key: String, every interval: Double, for seconds: Double) throws -> Int {
    var limiter = try OneShotLimiter(gaps: shipped().oneShotGaps ?? [:])
    return (0 ..< Int(seconds / interval)).count { limiter.admits(key, at: 10 + Double($0) * interval) }
}

@Test("scenario: carriers sound under sixty times a minute")
func carriersSoundUnderSixtyTimesAMinute() throws {
    let count = try starts(of: "carrierArrived", every: 0.1, for: 60)
    #expect(count < 60)
    #expect(count > 30, "carriers are still heard")
}

@Test("scenario: a gap longer than the counting window holds")
func longGapHolds() {
    var limiter = OneShotLimiter(gaps: ["carrierArrived": 1.5])
    let admitted = [10, 11.2, 11.6].map { limiter.admits("carrierArrived", at: $0) }
    #expect(admitted == [true, false, true])
}

@Test("scenario: a swiped road is not a machine gun")
func swipedRoadIsNotAMachineGun() throws {
    #expect(try starts(of: "buildingPlaced", every: 0.05, for: 2) <= 8)
}

@MainActor
@Test("scenario: a road plays the placement sound only")
func roadPlaysThePlacementSoundOnly() throws {
    var files: [String] = []
    let coordinator = try AudioCoordinator(bindings: shipped()) { files.append($0.cue.file) }
    let tile = TileCoordinate(x: 1, y: 1)
    coordinator.consume(events: [
        .buildingPlaced(building: EntityID(raw: 1), kind: .road, anchor: tile),
        .constructionCompleted(building: EntityID(raw: 1), kind: .road, anchor: tile)
    ])
    #expect(files.count == 1)
    #expect(files.first?.hasPrefix("ui/place-thunk") == true)
    coordinator.consume(events: [.constructionCompleted(building: EntityID(raw: 2), kind: .house, anchor: tile)])
    #expect(files.last?.hasPrefix("construction/chime") == true)
}

@MainActor
@Test("scenario: frequent sounds leave the music alone")
func frequentSoundsLeaveTheMusicAlone() throws {
    let bindings = try shipped()
    var written: [Float] = []
    let ducker = MusicDucker(
        inner: { _ in },
        readMusicVolume: { 1 },
        writeMusicVolume: { written.append($0) },
        ducks: bindings.ducksMusic(for:)
    )
    for event in ["carrierArrived", "buildingPlaced", "taxesCollected", "constructionCompleted", "marketTraded", "ui.tap"] {
        ducker.dispatch(DispatchedCue(cue: Bindings.Cue(file: "a.caf", bus: .sfx), event: event))
    }
    #expect(written.isEmpty)
    ducker.dispatch(DispatchedCue(cue: Bindings.Cue(file: "a.caf", bus: .sfx), event: "buildingCaughtFire"))
    #expect(written == [0.5])
}

/// The rival's and the player's town centre in a new archipelago game.
private struct Towns {
    let snapshot: WorldSnapshot
    let player: Building
    let rival: Building
}

private func towns() throws -> Towns {
    let snapshot = World.newGame(layout: .archipelago, seed: 1).snapshot()
    let centres = snapshot.buildings.values.filter { $0.kind == .townCenter }
    return try Towns(
        snapshot: snapshot,
        player: #require(centres.first { $0.owner == .player }),
        rival: #require(centres.first { $0.owner != .player })
    )
}

@MainActor
@Test("scenario: rival towns are silent")
func rivalTownsAreSilent() throws {
    let town = try towns()
    let (player, rival) = (town.player, town.rival)
    var heard: [String] = []
    let coordinator = try AudioCoordinator(bindings: shipped()) { heard.append($0.event ?? "") }
    coordinator.consumeSnapshot(town.snapshot)
    let events = { (building: Building) -> [WorldEvent] in
        [
            .buildingPlaced(building: building.id, kind: .house, anchor: building.anchor),
            .constructionCompleted(building: building.id, kind: .house, anchor: building.anchor),
            .carrierArrived(carrier: EntityID(raw: 9999), at: building.anchor, good: .wood, amount: 1),
            .productionResumed(producer: building.id, kind: .sawmill),
            .buildingCaughtFire(building: building.id, kind: .house)
        ]
    }
    coordinator.consume(events: events(rival))
    #expect(heard.isEmpty)
    #expect(!coordinator.hasActiveLoop(for: rival.id))
    coordinator.consume(events: events(player))
    #expect(heard.count == 5)
    heard = []
    coordinator.consume(events: [
        .tradeCompleted(rival: 1, good: .wood, quantity: 1, total: 1, direction: .bought),
        .orderFulfilled(order: 1, reward: 1)
    ])
    #expect(heard == ["tradeCompleted", "orderFulfilled"])
}

@Test("scenario: at most two of one workshop loop")
func atMostTwoOfOneWorkshopLoop() throws {
    let tiles = (1 ... 5).map { (EntityID(raw: UInt32($0)), TileCoordinate(x: $0, y: 0)) }
    let wanted = Dictionary(uniqueKeysWithValues: tiles.map { ($0.0, Optional($0.1)) })
    var sounds = Dictionary(uniqueKeysWithValues: tiles.map { ($0.0, "loop/sawmill.caf") })
    sounds[EntityID(raw: 5)] = "loop/mill.caf"
    let audible = try LoopSelection.audible(
        wanted, listener: TileCoordinate(x: 0, y: 0), sounds: sounds, perSound: #require(shipped().loopsPerSound)
    )
    #expect(audible == [EntityID(raw: 1), EntityID(raw: 2), EntityID(raw: 5)])
}

/// A stack on its own settings, so nothing it sets reaches the app's.
@MainActor
private func stack() throws -> AudioStack {
    let defaults = try #require(UserDefaults(suiteName: "calm-audio-\(UUID().uuidString)"))
    return AudioStack(bundle: .main, userDefaults: defaults)
}

@MainActor
@Test("scenario: mute and both sliders act at once")
func muteAndSlidersActAtOnce() throws {
    let stack = try stack()
    let engine = stack.engine
    let environment = try #require(engine.environmentNode)
    let volumes = { AudioBus.allCases.map { engine.bus($0).outputVolume } + [environment.volume] }
    stack.settings.musicVolume = 0.3
    stack.settings.sfxVolume = 0.2
    #expect(engine.bus(.music).outputVolume == 0.3)
    // The loop mixer feeds the environment node, which carries the volume.
    #expect(engine.bus(.loop).outputVolume == 1)
    #expect(environment.volume == 0.3)
    #expect(engine.bus(.sfx).outputVolume == 0.2)
    #expect(engine.bus(.ambient).outputVolume == 0.2)
    let before = volumes()
    stack.settings.isMuted = true
    #expect(volumes().allSatisfy { $0 == 0 })
    stack.settings.isMuted = false
    #expect(volumes() == before)
    engine.setSpatialEnabled(false)
    engine.setSpatialEnabled(true)
    #expect(engine.environmentNode?.volume == 0.3)
}

@MainActor
@Test("scenario: a slider moved during a duck keeps its value")
func sliderMovedDuringADuckKeepsItsValue() {
    let engine = AudioEngine()
    engine.setVolume(0.8, on: .music)
    engine.musicGain = 0.5
    engine.setVolume(0.4, on: .music)
    #expect(engine.bus(.music).outputVolume == 0.2)
    engine.musicGain = 1
    #expect(engine.bus(.music).outputVolume == 0.4)
}

/// The loudest sample of a second of tone played straight into the environment node, as a spatial
/// workshop loop is, rendered offline.
private func spatialPeak(of engine: AudioEngine) throws -> Float {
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
    try engine.start()
    defer { engine.stop() }
    player.scheduleBuffer(tone, at: nil)
    player.play()
    let rendered = try #require(AVAudioPCMBuffer(pcmFormat: output, frameCapacity: 4096))
    var peak: Float = 0
    for _ in 0 ..< 5 {
        _ = try audio.renderOffline(4096, to: rendered)
        let channels = try #require(rendered.floatChannelData)
        for frame in 0 ..< Int(rendered.frameLength) {
            peak = max(peak, abs(channels[0][frame]), abs(channels[1][frame]))
        }
    }
    return peak
}

@Test("scenario: muting silences spatial loops")
func mutingSilencesSpatialLoops() throws {
    let loud = AudioEngine()
    #expect(try spatialPeak(of: loud) > 0.05)
    let muted = AudioEngine()
    muted.isMuted = true
    #expect(try spatialPeak(of: muted) == 0)
    let quiet = AudioEngine()
    quiet.setVolume(0.25, on: .loop)
    let full = try spatialPeak(of: AudioEngine())
    #expect(try abs(spatialPeak(of: quiet) / full - 0.25) < 0.02)
}
