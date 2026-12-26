import CoreImage
import Foundation
import SpriteKit
import Testing
@testable import CityCore
@testable import CityRender2D

// rendering-2_5d scenarios of openspec/changes/show-the-road-gap (design D4).

private func at(_ x: Int, _ y: Int) -> TileCoordinate {
    TileCoordinate(x: x, y: y)
}

private let gapTiles = [at(7, 10), at(8, 10), at(9, 10)]

private func gap(tiles: [TileCoordinate] = gapTiles, blocked: [TileCoordinate] = []) -> RoadGap {
    RoadGap(
        tiles: tiles,
        ownRoad: [at(5, 10), at(6, 10)],
        joinedRoad: [at(10, 10)],
        target: RoadGap.Target(id: EntityID(raw: 2), kind: .townCenter),
        cost: Int64(tiles.count) * 5,
        blocked: blocked.map { RoadGap.Blocked(tile: $0, reason: .terrainNotBuildable) }
    )
}

@MainActor
private func scene(showing shown: @escaping () -> RoadGap?) -> IsoWorldScene {
    let scene = IsoWorldScene()
    scene.size = CGSize(width: 1024, height: 768)
    scene.roadGapProvider = shown
    scene.reconcileRoadGap()
    return scene
}

@MainActor
private func shapes(_ name: String, in scene: IsoWorldScene) -> [SKShapeNode] {
    scene.roadGapLayer.children.filter { $0.name == name }.compactMap { $0 as? SKShapeNode }
}

/// Which of `tiles` the shapes called `name` cover.
@MainActor
private func covered(_ tiles: [TileCoordinate], by name: String, in scene: IsoWorldScene) -> [TileCoordinate] {
    let paths = shapes(name, in: scene).compactMap(\.path)
    return tiles.filter { tile in paths.contains { $0.contains(IsoMath.screenPoint(forTile: tile)) } }
}

@MainActor
@Test("scenario: a ghost stands on every missing tile")
func aGhostOnEveryMissingTile() {
    let scene = scene { gap() }
    #expect(covered(gapTiles, by: RoadGapLayerNode.missingName, in: scene) == gapTiles)
    #expect(shapes(RoadGapLayerNode.crossName, in: scene).isEmpty)
    #expect(shapes(RoadGapLayerNode.blockedName, in: scene).isEmpty)
    #expect(covered([at(5, 10), at(6, 10)], by: RoadGapLayerNode.ownRoadName, in: scene).count == 2)
    #expect(covered([at(10, 10)], by: RoadGapLayerNode.joinedRoadName, in: scene).count == 1)
}

@MainActor
@Test("scenario: a blocked tile is crossed out, not offered")
func aBlockedTileIsCrossedOut() {
    let scene = scene { gap(blocked: [at(8, 10)]) }
    #expect(covered(gapTiles, by: RoadGapLayerNode.missingName, in: scene) == [at(7, 10), at(9, 10)])
    #expect(covered(gapTiles, by: RoadGapLayerNode.blockedName, in: scene) == [at(8, 10)])
    let cross = shapes(RoadGapLayerNode.crossName, in: scene).first?.path?.boundingBoxOfPath
    #expect(cross.map { CGPoint(x: $0.midX, y: $0.midY) } == IsoMath.screenPoint(forTile: at(8, 10)))
}

@MainActor
@Test("the gap is seen over the night and under the status icons")
func theGapIsSeenOverTheNight() {
    let scene = scene { gap() }
    #expect(scene.roadGapLayer.parent === scene)
    #expect(scene.roadGapLayer.zPosition > 96)
    #expect(scene.roadGapLayer.zPosition < 100)
}

@MainActor
@Test("the layer follows the gap and leaves with it")
func theLayerFollowsTheGap() {
    var shown: RoadGap? = gap()
    let scene = scene { shown }
    let first = shapes(RoadGapLayerNode.missingName, in: scene).first
    scene.reconcileRoadGap()
    #expect(shapes(RoadGapLayerNode.missingName, in: scene).first === first)
    shown = gap(tiles: [at(7, 10)])
    scene.reconcileRoadGap()
    #expect(covered(gapTiles, by: RoadGapLayerNode.missingName, in: scene) == [at(7, 10)])
    shown = nil
    scene.reconcileRoadGap()
    #expect(scene.roadGapLayer.children.isEmpty)
}

/// WCAG relative luminance.
private func luminance(_ colour: CIColor) -> Double {
    func linear(_ part: CGFloat) -> Double {
        part <= 0.04045 ? Double(part) / 12.92 : pow((Double(part) + 0.055) / 1.055, 2.4)
    }
    return 0.2126 * linear(colour.red) + 0.7152 * linear(colour.green) + 0.0722 * linear(colour.blue)
}

@Test("scenario: the gap is readable on every ground")
func theGhostsEdgeStandsOut() throws {
    let light = try #require(CIColor(color: RoadGapLayerNode.edgeColour))
    let dark = try #require(CIColor(color: RoadGapLayerNode.underEdgeColour))
    for step in 0 ... 100 {
        let grey = CGFloat(step) / 100
        let ground = luminance(CIColor(red: grey, green: grey, blue: grey))
        let shaded = CGFloat(dark.alpha)
        let under = luminance(CIColor(
            red: dark.red * shaded + grey * (1 - shaded),
            green: dark.green * shaded + grey * (1 - shaded),
            blue: dark.blue * shaded + grey * (1 - shaded)
        ))
        let onLight = (luminance(light) + 0.05) / (ground + 0.05)
        let onDark = (ground + 0.05) / (under + 0.05)
        #expect(max(onLight, onDark) >= 3, "on grey \(grey)")
    }
}
