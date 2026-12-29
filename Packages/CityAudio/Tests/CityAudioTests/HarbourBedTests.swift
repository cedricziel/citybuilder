import AVFoundation
import CityCore
import Foundation
import Testing
@testable import CityAudio

// Spec `audio-playback`: "The harbour is heard only at a harbour".

private let shore = "ambient/coast.caf"
private let harbour = "ambient/harbour.caf"
/// Where the player looks: on the coast of the map below.
private let view = TileCoordinate(x: 9, y: 20)

/// A 40×40 map, land in the west (x < 10) and sea in the east, with `buildings` on it.
private func town(_ buildings: [Building] = []) -> WorldSnapshot {
    let grid = (0 ..< 1600).map { $0 % 40 < 10 ? TerrainType.grass : .water }
    return WorldSnapshot(
        tickCount: 0, simulatedTime: .zero, mapWidth: 40, mapHeight: 40, terrainGrid: grid, occupiedTiles: [:],
        buildings: Dictionary(uniqueKeysWithValues: buildings.map { ($0.id, $0) }), carriers: [],
        economy: Economy(), totalPopulation: 0, camera: Camera(), date: GameDate(year: 1200, season: .summer)
    )
}

private func building(
    _ kind: BuildingKind = .port, at anchor: TileCoordinate = view, state: BuildingState = .operational,
    owner: Owner = .player, ruinOf: BuildingKind? = nil
) -> Building {
    Building(id: EntityID(raw: 1), kind: kind, anchor: anchor, state: state, owner: owner, ruinOf: ruinOf)
}

@MainActor
private final class Coast {
    var playing: [String: Float] = [:]
    lazy var scene = AmbientScene(
        seasons: [.summer: "ambient/summer.caf"],
        coast: shore,
        harbour: harbour,
        start: { [unowned self] path in playing[path] = 0 },
        setGain: { [unowned self] path, gain in playing[path] = gain },
        stop: { [unowned self] path in playing[path] = nil }
    )

    init(_ snapshot: WorldSnapshot) {
        scene.consumeSnapshot(snapshot)
        scene.setView(viewOn(view))
    }

    /// `count` tenths of a second, returning the largest step the harbour bed took.
    @discardableResult
    func tick(_ count: Int = 40) -> Float {
        var largest: Float = 0
        for _ in 0 ..< count {
            let before = playing[harbour] ?? 0
            scene.tick(dt: 0.1)
            largest = max(largest, abs((playing[harbour] ?? 0) - before))
        }
        return largest
    }
}

@MainActor
@Test("scenario: an empty shore has no harbour")
func emptyShoreHasNoHarbour() {
    let coast = Coast(town())
    coast.tick()
    #expect((coast.playing[shore] ?? 0) > 0.5)
    #expect(coast.playing[harbour] == nil)
}

@MainActor
@Test("scenario: a working port or shipyard brings in the harbour", arguments: [BuildingKind.port, .shipyard])
func workingPortBringsInTheHarbour(kind: BuildingKind) throws {
    let coast = Coast(town([building(kind)]))
    coast.tick()
    // Level with the shore bed, as the two were rendered from one scene.
    #expect(try #require(coast.playing[harbour]) == coast.playing[shore])
}

@MainActor
@Test(
    "scenario: a site, a fire, ruins or a rival's port is no harbour",
    arguments: [
        building(state: .planned), building(state: .constructing), building(state: .burning),
        building(.ruins, ruinOf: .port), building(owner: .rival(1)), building(.sawmill)
    ]
)
func onlyAWorkingPortCounts(other: Building) {
    let coast = Coast(town([other]))
    coast.tick()
    #expect(coast.playing[harbour] == nil)
}

/// The harbour bed's level for a port `away` tiles below the middle of the view.
@MainActor
private func level(away: Int, zoom: Double = 1) -> Float {
    let coast = Coast(town([building(at: TileCoordinate(x: view.x + away, y: view.y + away))]))
    coast.scene.setView(viewOn(view, zoom: zoom))
    coast.tick()
    return coast.playing[harbour] ?? 0
}

@MainActor
@Test("scenario: the harbour is heard by where it is on screen")
func harbourIsHeardByWhereItIsOnScreen() {
    let middle = level(away: 0)
    let low = level(away: 8)
    #expect(middle > low)
    #expect(low > 0)
    #expect(level(away: 24) == 0, "far off screen")
}

@MainActor
@Test("scenario: zooming out leaves the harbour behind")
func zoomingOutLeavesTheHarbourBehind() {
    #expect(level(away: 0, zoom: 1) > 0)
    #expect(level(away: 0, zoom: 0.25) == 0)
}

@MainActor
@Test("scenario: the harbour comes and goes without a jump")
func harbourComesAndGoesWithoutAJump() {
    let coast = Coast(town())
    coast.tick()
    // A tenth of a second moves the harbour by 0.05 at most.
    let step: Float = 0.0501
    coast.scene.consumeSnapshot(town([building()]))
    #expect(coast.tick() <= step, "finished")
    #expect((coast.playing[harbour] ?? 0) > 0.5)
    coast.scene.setView(viewOn(TileCoordinate(x: view.x, y: view.y - 18)))
    #expect(coast.tick() <= step, "panned away")
    #expect(coast.playing[harbour] == nil)
    coast.scene.setView(viewOn(view))
    #expect(coast.tick() <= step, "panned back")
    coast.scene.consumeSnapshot(town())
    #expect(coast.tick() <= step, "demolished")
    #expect(coast.playing[harbour] == nil)
}

/// A bundle whose shore and harbour beds are the same steady level and whose season bed is silent.
private func steadyBundle(format: AVAudioFormat) throws -> Bundle {
    let folder = URL.temporaryDirectory.appending(path: "harbour-\(UUID().uuidString).bundle")
    try FileManager.default.createDirectory(at: folder.appending(path: "ambient"), withIntermediateDirectories: true)
    for (path, level) in [(shore, Float(0.2)), (harbour, 0.2), ("ambient/summer.caf", 0)] {
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 88200))
        buffer.frameLength = 88200
        let samples = try #require(buffer.floatChannelData)
        for frame in 0 ..< 88200 {
            samples[0][frame] = level
        }
        let file = try AVAudioFile(forWriting: folder.appending(path: path), settings: format.settings)
        try file.write(from: buffer)
    }
    return try #require(Bundle(url: folder))
}

/// Each player on the engine and where it leads, for the message of a failed check.
@MainActor
private func players(of engine: AudioEngine) -> String {
    let audio = engine.underlyingEngine
    let nodes = audio.attachedNodes.compactMap { $0 as? AVAudioPlayerNode }
    let lines = nodes.map { node -> String in
        var way: [AVAudioNode] = []
        var current: AVAudioNode = node
        for _ in 0 ..< 3 {
            guard let next = audio.outputConnectionPoints(for: current, outputBus: 0).first?.node else { break }
            way.append(next)
            current = next
        }
        let bed = way.first === engine.workBeds ? "harbour" : way.first === engine.bus(.ambient) ? "ambient" : "unwired"
        let boxed = AudioNodeQueue.Box(node)
        let queue = engine.nodes
        let state = queue.queue.sync {
            "playing \(boxed.value.isPlaying), volume \(boxed.value.volume), files \(queue.queued(on: boxed.value)?.files ?? 0)"
        }
        return "\(bed): \(state), to the main mixer \(way.contains { $0 === audio.mainMixerNode })"
    }
    return "\(nodes.count) players attached: " + lines.joined(separator: "; ")
}

/// Renders until two readings in a row are right, so that a passing blip doesn't count: on a busy
/// machine the first renders after a start of the engine have read short. Returns the last reading,
/// and every reading with the players when the two never came.
@MainActor
private func render(
    _ engine: AudioEngine, into rendered: AVAudioPCMBuffer, until isRight: (_ now: Float, _ before: Float) -> Bool
) async throws -> (level: Float, missed: String?) {
    var seen: [String] = []
    var before: Float = 0
    var rightInARow = 0
    for _ in 0 ..< 40 where rightInARow < 2 {
        engine.nodes.settle()
        let status = try engine.underlyingEngine.renderOffline(4096, to: rendered)
        let now = try #require(rendered.floatChannelData)[0][4000]
        seen.append("\(now) (status \(status.rawValue))")
        rightInARow = status == .success && isRight(now, before) ? rightInARow + 1 : 0
        before = now
        try await Task.sleep(for: .milliseconds(20))
    }
    return (before, rightInARow == 2 ? nil : "\(seen.joined(separator: ", ")). \(players(of: engine))")
}

/// Renders offline: nothing is heard.
@MainActor
@Test("scenario: a paused game quietens the harbour")
func pausedGameQuietensTheHarbour() async throws {
    let engine = AudioEngine(spatialEnabled: false)
    let audio = engine.underlyingEngine
    let stereo = try #require(AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2))
    try audio.enableManualRenderingMode(.offline, format: stereo, maximumFrameCount: 4096)
    let mono = try #require(AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1))
    let player = try EngineCuePlayer(engine: engine, bundle: steadyBundle(format: mono), oneShotPoolSize: 0)
    let section = Bindings.AmbientSection(seasons: ["summer": "ambient/summer.caf"], coast: shore, harbour: harbour)
    let scene = try #require(AmbientScene(section: section, player: player))
    scene.consumeSnapshot(town([building()]))
    scene.setView(viewOn(view))
    for _ in 0 ..< 40 {
        scene.tick(dt: 0.1)
    }
    defer { engine.stop() }
    let rendered = try #require(AVAudioPCMBuffer(pcmFormat: stereo, frameCapacity: 4096))
    func level() throws -> Float {
        engine.nodes.queue.sync {}
        // The second buffer is past any volume ramp.
        _ = try audio.renderOffline(4096, to: rendered)
        _ = try audio.renderOffline(4096, to: rendered)
        return try #require(rendered.floatChannelData)[0][4000]
    }
    // Above 0.1 both beds sound: one alone stays under it.
    let first = try await render(engine, into: rendered) { now, before in now > 0.1 && abs(now - before) < 0.01 }
    try #require(first.missed == nil, "read \(first.missed ?? "")")
    let running = first.level

    let quiet = QuietWhenAway(engine: engine)
    quiet.setGamePaused(true)
    for _ in 0 ..< 20 {
        quiet.workFade.tick(dt: 0.025)
    }
    // The shore, as loud as the harbour, is left.
    #expect(try abs(level() - running / 2) < 0.01)
    quiet.setGamePaused(false)
    for _ in 0 ..< 20 {
        quiet.workFade.tick(dt: 0.025)
    }
    #expect(try abs(level() - running) < 0.01)

    // A harbour that comes back after a new start of the engine is heard again.
    scene.endSession()
    engine.stop()
    scene.consumeSnapshot(town([building()]))
    scene.setView(viewOn(view))
    for _ in 0 ..< 40 {
        scene.tick(dt: 0.1)
    }
    let again = try await render(engine, into: rendered) { now, _ in abs(now - running) < 0.01 }
    #expect(again.missed == nil, "running \(running), after the restart \(again.missed ?? "")")
}

@Test("scenario: the shipped bindings name the harbour bed")
func shippedBindingsNameTheHarbourBed() throws {
    let folder = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Resources/Audio")
    let manifest = try Manifest.load(from: Data(contentsOf: folder.appendingPathComponent("manifest.json")))
    let bindings = try Bindings.load(
        from: Data(contentsOf: folder.appendingPathComponent("bindings.json")), manifest: manifest
    )
    #expect(bindings.ambient?.harbour == harbour)
    #expect(bindings.allFilePaths.contains(harbour))
    #expect(FileManager.default.fileExists(atPath: folder.appendingPathComponent(harbour).path))
}
