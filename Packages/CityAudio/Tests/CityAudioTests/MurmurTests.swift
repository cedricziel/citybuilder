import AVFoundation
import CityCore
import Foundation
import Testing
@testable import CityAudio

// Spec `audio-playback`: "A town seen from above murmurs".

private let murmur = "ambient/town-murmur.caf"
private let middle = TileCoordinate(x: 20, y: 20)

@MainActor
private final class Voice: LoopVoice {
    func start() {}
    func stop() {}
    func setGain(_: Float) {}
    func setPan(_: Float) {}
}

/// How loud the murmur is to be with `workshops` working in the middle of a view at `zoom`.
@MainActor
private func level(workshops: Int, zoom: Double, at tile: TileCoordinate = middle) -> Double {
    let mixer = EntityLoopMixer { _, _ in Voice() }
    mixer.setView(viewOn(middle, zoom: zoom))
    for raw in 0 ..< workshops {
        let cue = Bindings.Cue(file: "loop/a.caf", bus: .loop, loop: true)
        mixer.want(DispatchedCue(cue: cue, position: tile, entity: EntityID(raw: UInt32(raw + 1))))
    }
    return mixer.murmur
}

@MainActor
@Test("scenario: a town seen from above murmurs")
func townSeenFromAboveMurmurs() {
    #expect(level(workshops: 12, zoom: 1) == 0, "close enough to hear each workshop")
    #expect(level(workshops: 12, zoom: 0.25) == 1)
    let between = level(workshops: 12, zoom: 0.55)
    #expect(between > 0.1 && between < 0.9)
}

@MainActor
@Test("scenario: the more work in view, the louder the murmur")
func moreWorkMurmursLouder() {
    #expect(level(workshops: 0, zoom: 0.25) == 0)
    // Every workshop counts, not only the eight that could have a player.
    #expect(level(workshops: 3, zoom: 0.25) == 0.5)
    #expect(level(workshops: 30, zoom: 0.25) == 1)
    #expect(level(workshops: 12, zoom: 0.25, at: TileCoordinate(x: 90, y: 20)) == 0, "off screen")
}

@MainActor
private final class Scene {
    var playing: [String: Float] = [:]
    var work = 0.0
    lazy var scene = AmbientScene(
        seasons: [.summer: "ambient/summer.caf"],
        coast: nil,
        murmur: murmur,
        work: { [unowned self] in work },
        start: { [unowned self] path in playing[path] = 0 },
        setGain: { [unowned self] path, gain in playing[path] = gain },
        stop: { [unowned self] path in playing[path] = nil }
    )

    let snapshot = WorldSnapshot(
        tickCount: 0, simulatedTime: .zero, mapWidth: 0, mapHeight: 0, terrainGrid: [], occupiedTiles: [:],
        buildings: [:], carriers: [], economy: Economy(), totalPopulation: 0, camera: Camera(),
        date: GameDate(year: 1200, season: .summer)
    )

    init() {
        scene.consumeSnapshot(snapshot)
    }

    /// The largest step the murmur took in `count` tenths of a second.
    @discardableResult
    func tick(_ count: Int = 40) -> Float {
        var largest: Float = 0
        for _ in 0 ..< count {
            let before = playing[murmur] ?? 0
            scene.tick(dt: 0.1)
            largest = max(largest, abs((playing[murmur] ?? 0) - before))
        }
        return largest
    }
}

@MainActor
@Test("scenario: the murmur comes and goes without a jump")
func murmurGlides() {
    let town = Scene()
    town.tick()
    #expect(town.playing[murmur] == nil)
    town.work = 1
    #expect(town.tick() <= 0.0501)
    #expect(town.playing[murmur] == AmbientScene.murmurLevel)
    town.work = 0
    #expect(town.tick() <= 0.0501)
    #expect(town.playing[murmur] == nil)
}

@MainActor
@Test("scenario: a faint murmur does not start and stop")
func faintMurmurHolds() {
    let town = Scene()
    town.work = 0.02
    town.tick()
    #expect(town.playing[murmur] == nil)
    town.work = 0.1
    town.tick()
    town.work = 0.02
    town.tick()
    #expect(town.playing[murmur] != nil)
    town.work = 0.003
    town.tick()
    #expect(town.playing[murmur] == nil)
}

/// On the workshops' bus it follows their volume, and goes quiet with them when the game is paused.
@MainActor
@Test("scenario: the murmur plays with the workshops")
func murmurPlaysWithTheWorkshops() throws {
    let folder = URL.temporaryDirectory.appending(path: "murmur-\(UUID().uuidString).bundle")
    try FileManager.default.createDirectory(at: folder.appending(path: "ambient"), withIntermediateDirectories: true)
    let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2))
    let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 4410))
    buffer.frameLength = 4410
    try AVAudioFile(forWriting: folder.appending(path: murmur), settings: format.settings).write(from: buffer)
    let engine = AudioEngine()
    let player = try EngineCuePlayer(engine: engine, bundle: #require(Bundle(url: folder)), oneShotPoolSize: 0)
    let section = Bindings.AmbientSection(seasons: ["summer": "ambient/summer.caf"], murmur: murmur)
    let scene = try #require(AmbientScene(section: section, player: player))
    scene.consumeSnapshot(Scene().snapshot)
    let workshop = Bindings.Cue(file: murmur, bus: .loop, loop: true)
    player.setView(viewOn(middle, zoom: 0.25))
    for raw: UInt32 in 1 ... 12 {
        player.play(DispatchedCue(cue: workshop, position: middle, entity: EntityID(raw: raw)))
    }
    scene.tick(dt: 0.1)
    engine.nodes.queue.sync {}
    defer { engine.stop() }
    let graph = engine.underlyingEngine
    let node = try #require(graph.attachedNodes.first { $0 is AVAudioPlayerNode })
    #expect(graph.outputConnectionPoints(for: node, outputBus: 0).first?.node === engine.bus(.loop))
}

@Test("scenario: the shipped bindings name the murmur")
func shippedBindingsNameTheMurmur() throws {
    let folder = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Resources/Audio")
    let manifest = try Manifest.load(from: Data(contentsOf: folder.appendingPathComponent("manifest.json")))
    let bindings = try Bindings.load(
        from: Data(contentsOf: folder.appendingPathComponent("bindings.json")), manifest: manifest
    )
    #expect(bindings.ambient?.murmur == murmur)
    #expect(bindings.allFilePaths.contains(murmur))
    #expect(FileManager.default.fileExists(atPath: folder.appendingPathComponent(murmur).path))
}
