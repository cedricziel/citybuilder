import SpriteKit
import Testing
@testable import CityCore
@testable import CityRender2D

// Scenarios from openspec/specs/rendering-2_5d: the armed building's art (#890).

@MainActor
private final class Loader: SpriteLoading {
    var started: [String] = []

    func startLoading(_ name: String, ready: @escaping @Sendable () -> Void) -> SKTexture? {
        started.append(name)
        ready()
        return SKTexture()
    }

    func adopt(_: SKTexture, named _: String) {}
    func releaseSnow() {}
}

private func emptyTown() -> WorldSnapshot {
    var world = World.fixtureWithTerrain(width: 24, height: 24, fill: .grass, seed: 1)
    world.camera = Camera(centerX: 12, centerY: 12, zoom: 1)
    return world.snapshot()
}

/// A scene on an empty town that polls `armed`, run for `frames`.
@MainActor
private func scene(armed: BuildingKind?, loader: Loader, frames: Int) -> IsoWorldScene {
    let scene = IsoWorldScene()
    let source = FixedSnapshotSource(emptyTown())
    scene.dataSource = source
    scene.spriteLoader = loader
    scene.armedKindProvider = { armed }
    for frame in 0 ..< frames {
        scene.update(Double(frame) / 60)
    }
    return scene
}

@MainActor
@Test("scenario: arming a building loads its art")
func scenarioArmingLoadsArt() {
    let loader = Loader()
    let shown = scene(armed: .lumberjackHut, loader: loader, frames: 80)
    let names = shown.armedSpriteNames(for: .lumberjackHut, in: emptyTown())
    #expect(loader.started == names, "each once, in order")
    #expect(names.first?.hasPrefix("building-lumberjack") == true)
    #expect(names.contains { $0.contains("constructing") })
}

@MainActor
@Test("scenario: nothing is loaded without a building armed")
func scenarioNothingArmed() {
    let loader = Loader()
    _ = scene(armed: nil, loader: loader, frames: 20)
    #expect(loader.started == [])
}

/// The names of every sprite in the shipped atlases; the test bundle has none compiled.
private func shippedSprites() throws -> [String] {
    try atlasFiles().map { String($0.dropLast(4).split(separator: "@")[0]) }
}

@MainActor
@Test(
    "scenario: what is loaded is what a new building draws",
    arguments: [BuildingKind.lumberjackHut, .house, .warehouse, .port, .shipyard, .road, .windmill]
)
func scenarioLoadedIsDrawn(kind: BuildingKind) throws {
    try SpriteAtlas.stub(Dictionary(shippedSprites().map { ($0, SKTexture()) }, uniquingKeysWith: { first, _ in first }))
    defer { SpriteAtlas.stub([:]) }
    let town = emptyTown()
    let scene = IsoWorldScene()
    let prepared = Set(scene.armedSpriteNames(for: kind, in: town))
    let footprint = BuildingCatalog.spec(for: kind).footprint
    let onShore = BuildingCatalog.spec(for: kind).shorePlacement != nil
    let frames = SpriteAnimation.entry(for: .buildingConstructing(kind))?.frameCount

    SpriteAnimation.forgetActions()
    defer { SpriteAnimation.forgetActions() }
    let asked = SpriteAtlasCache.AskedNames()
    SpriteAtlasCache.$askedNames.withValue(asked) {
        for orientation in onShore ? ShoreOrientation.allCases.map(Optional.some) : [nil] {
            for frame in 0 ... (frames ?? 1) {
                let done = frame == (frames ?? 1)
                _ = scene.makeBuildingNode(for: SpriteSpec(coord: TileCoordinate(x: 12, y: 12), kind: .building(
                    kind: kind, state: done ? .operational : .constructing, footprint: footprint,
                    constructionFrameIndex: done || frames == nil ? nil : frame, orientation: orientation,
                    isWaitingForMaterials: !done
                )))
            }
        }
    }
    #expect(!asked.names.isEmpty)
    #expect(asked.names.subtracting(prepared).sorted() == [])
}
