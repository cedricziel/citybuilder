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
        scene.setListener(view)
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

@MainActor
@Test("scenario: the harbour fades with distance")
func harbourFadesWithDistance() {
    // Distance to the nearest tile it covers: full within 6 tiles, gone at 12.
    let nearness = { (away: Int) in
        AmbientScene.harbourNearness(in: town([building(at: TileCoordinate(x: view.x, y: view.y + away))]), from: view)
    }
    #expect(nearness(0) == 1)
    #expect(nearness(6) == 1)
    #expect(abs(nearness(9) - 0.5) < 1e-9)
    #expect(nearness(12) == 0)
    #expect(nearness(19) == 0)
}

@MainActor
@Test("scenario: the harbour comes and goes without a jump")
func harbourComesAndGoesWithoutAJump() {
    let coast = Coast(town())
    coast.tick()
    // A tenth of a second moves a bed by 0.025 at most.
    let step: Float = 0.0251
    coast.scene.consumeSnapshot(town([building()]))
    #expect(coast.tick() <= step, "finished")
    #expect((coast.playing[harbour] ?? 0) > 0.5)
    coast.scene.setListener(TileCoordinate(x: view.x, y: view.y + 15))
    #expect(coast.tick() <= step, "panned away")
    #expect(coast.playing[harbour] == nil)
    coast.scene.setListener(view)
    #expect(coast.tick() <= step, "panned back")
    coast.scene.consumeSnapshot(town())
    #expect(coast.tick() <= step, "demolished")
    #expect(coast.playing[harbour] == nil)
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
