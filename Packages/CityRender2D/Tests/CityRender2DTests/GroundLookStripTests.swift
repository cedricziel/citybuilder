import CityCore
import SpriteKit
import Synchronization
import Testing
@testable import CityRender2D

// Issue #476: a season change copied every image back from the GPU once per cell.

/// A 128 x 64 tile of noise, half of it see-through, so a wrong, missing or reordered image changes pixels.
private func tileTexture(_ seed: UInt64) -> SKTexture {
    var state = seed
    var bytes = [UInt8](repeating: 0, count: 128 * 64 * 4)
    for index in stride(from: 0, to: bytes.count, by: 4) {
        state = state &* 6_364_136_223_846_793_005 &+ 1
        guard state >> 63 == 0 else { continue }
        bytes.replaceSubrange(
            index ..< index + 4,
            with: [UInt8(state >> 16 & 0xFF), UInt8(state >> 24 & 0xFF), UInt8(state >> 32 & 0xFF), 255]
        )
    }
    return SKTexture(data: Data(bytes), size: CGSize(width: 128, height: 64))
}

/// Two looks over three frames, sharing images between cells as the game's looks do.
private func samplePlan() -> GroundLookStripPlan {
    let names = ["grass-0", "grass-1", "grass-2", "water-0", "water-1", "water-2"]
    let textures = Dictionary(uniqueKeysWithValues: names.enumerated().map { ($1, tileTexture(UInt64($0 + 1))) })
    let cells = [
        (0 ..< 3).map { (look: "grass-\($0)", base: "grass-0") },
        (0 ..< 3).map { (look: "water-\($0)", base: "water-\($0)") }
    ]
    return GroundLookStripPlan(key: "sample", cells: cells, textures: textures)
}

private func pixels(_ image: CGImage) throws -> [UInt8] {
    var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
    try bytes.withUnsafeMutableBytes { buffer in
        let context = try #require(CGContext(
            data: buffer.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    }
    return bytes
}

@Test("A look strip copies each image back only once")
func lookStripCopiesEachImageOnce() {
    let plan = samplePlan()
    var reads: [ObjectIdentifier: Int] = [:]
    _ = plan.draw { texture in
        reads[ObjectIdentifier(texture), default: 0] += 1
        return texture.cgImage()
    }
    #expect(reads.count == plan.textures.count)
    #expect(reads.values.allSatisfy { $0 == 1 }, "\(reads.values.sorted())")
}

@Test("A look strip has the pixels of one that copies its images again for every cell")
func lookStripKeepsItsPixels() throws {
    let plan = samplePlan()
    // Each cell drawn the plain way: the base image round it, the look in its middle.
    let context = try #require(CGContext(
        data: nil, width: 256 * 3, height: 128 * 2, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ))
    let offsets = [(-2, 0), (2, 0), (0, -2), (0, 2), (-1, -1), (1, -1), (-1, 1), (1, 1), (0, 0)]
    for (row, cells) in plan.cells.enumerated() {
        for (column, cell) in cells.enumerated() {
            context.saveGState()
            context.clip(to: CGRect(x: column * 256, y: row * 128, width: 256, height: 128))
            for (dx, dy) in offsets {
                let name = dx == 0 && dy == 0 ? cell.look : cell.base
                let image = try #require(plan.textures[name]).cgImage()
                context.draw(image, in: CGRect(x: column * 256 + 64 + dx * 64, y: row * 128 + 32 + dy * 32, width: 128, height: 64))
            }
            context.restoreGState()
        }
    }
    let expected = try #require(context.makeImage())
    let drawn = try #require(plan.draw { $0.cgImage() })
    #expect(drawn.width == expected.width && drawn.height == expected.height)
    #expect(try pixels(drawn) == pixels(expected))
}

/// Counts the strip reads by thread; `gate` holds back the ones off the main thread.
private final class Reads: Sendable {
    private let onMain = Mutex<[Bool]>([])
    let gate = DispatchGroup()

    var main: Int {
        onMain.withLock { $0.count { $0 } }
    }

    var background: Int {
        onMain.withLock { $0.count { !$0 } }
    }

    func read(_ texture: SKTexture) -> CGImage {
        let isMain = Thread.isMainThread
        if !isMain { gate.wait() }
        onMain.withLock { $0.append(isMain) }
        return texture.cgImage()
    }
}

/// A grass town, shown in whichever season the test sets.
@MainActor
private final class Town: IsoWorldDataSource {
    var season = Season.spring
    private let base = World.fixtureWithTerrain(width: 6, height: 6, fill: .grass, seed: 1).snapshot()

    func currentSnapshot() -> WorldSnapshot? {
        WorldSnapshot(
            tickCount: base.tickCount, simulatedTime: base.simulatedTime, mapWidth: 6, mapHeight: 6, terrainGrid: base.terrainGrid,
            occupiedTiles: [:], buildings: [:], carriers: base.carriers, economy: base.economy,
            totalPopulation: base.totalPopulation, camera: Camera(centerX: 3, centerY: 3, zoom: 1),
            date: GameDate(year: 1200, season: season)
        )
    }
}

@MainActor
private func scene(_ town: Town, _ strips: GroundLookStrips) -> IsoWorldScene {
    let scene = IsoWorldScene()
    scene.size = CGSize(width: 1024, height: 768)
    scene.hasSprite = { _ in true }
    scene.lookStrips = strips
    scene.dataSource = town
    return scene
}

@MainActor
private func shownLooks(_ scene: IsoWorldScene) throws -> SKTexture {
    try #require(scene.groundBackdropNode?.shader?.uniformNamed("u_looks")?.textureValue)
}

@MainActor
@Test("scenario: The next season's ground is drawn ahead")
func nextSeasonsGroundIsDrawnAhead() async throws {
    let (town, reads) = (Town(), Reads())
    let strips = GroundLookStrips(read: { reads.read($0) })
    let scene = scene(town, strips)
    scene.update(100)
    let (spring, atStart) = try (shownLooks(scene), reads.main)
    #expect(atStart > 0)

    scene.update(100 + IsoWorldScene.groundLookSettleTime)
    await strips.preparation?.value
    #expect(reads.background > 0, "autumn, past summer which looks like spring")
    town.season = .summer
    scene.update(110)
    town.season = .autumn
    scene.update(111)
    #expect(reads.main == atStart, "the change drew nothing")
    #expect(try shownLooks(scene) !== spring)

    // Then winter, once autumn has settled.
    let autumnReads = reads.background
    scene.update(111 + IsoWorldScene.groundLookSettleTime)
    await strips.preparation?.value
    town.season = .winter
    scene.update(120)
    #expect(reads.background > autumnReads && reads.main == atStart)
}

@MainActor
@Test("Nothing is drawn ahead before the town has settled")
func nothingIsDrawnAheadBeforeTheTownHasSettled() {
    let (town, reads) = (Town(), Reads())
    let strips = GroundLookStrips(read: { reads.read($0) })
    let scene = scene(town, strips)
    town.season = .summer
    scene.update(100)
    let atStart = reads.main
    scene.update(99.9 + IsoWorldScene.groundLookSettleTime)
    #expect(strips.preparation == nil)
    // Loaded just before the change: drawn on demand.
    town.season = .autumn
    scene.update(100 + IsoWorldScene.groundLookSettleTime)
    #expect(reads.main > atStart && reads.background == 0)
}

@MainActor
@Test("A season that arrives before its ground is drawn ahead is drawn at once")
func seasonArrivingBeforeItsGroundIsDrawnAtOnce() async throws {
    let (town, reads) = (Town(), Reads())
    let strips = GroundLookStrips(read: { reads.read($0) })
    let scene = scene(town, strips)
    scene.update(100)
    let (spring, atStart) = try (shownLooks(scene), reads.main)
    reads.gate.enter()
    scene.update(100 + IsoWorldScene.groundLookSettleTime)
    let preparation = try #require(strips.preparation)

    town.season = .autumn
    scene.update(110)
    let autumn = try shownLooks(scene)
    #expect(autumn !== spring && reads.main > atStart)

    // The late strip changes nothing on screen.
    reads.gate.leave()
    await preparation.value
    town.season = .spring
    scene.update(111)
    town.season = .autumn
    scene.update(112)
    #expect(try shownLooks(scene) === autumn)
}

@MainActor
@Test("Drawing ahead keeps no town alive")
func drawingAheadKeepsNoTownAlive() async throws {
    let reads = Reads()
    let strips = GroundLookStrips(read: { reads.read($0) })
    reads.gate.enter()
    weak var left: IsoWorldScene?
    autoreleasepool {
        let town = Town()
        let scene = scene(town, strips)
        scene.update(100)
        scene.update(100 + IsoWorldScene.groundLookSettleTime)
        left = scene
    }
    let preparation = try #require(strips.preparation)
    // The ground macro field's build holds the scene for a moment; the held preparation must not.
    for _ in 0 ..< 500 where left != nil {
        try await Task.sleep(for: .milliseconds(10))
    }
    #expect(left == nil)
    reads.gate.leave()
    await preparation.value
    #expect(strips.preparation == nil)
}
