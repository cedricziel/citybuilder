import Foundation
import Observation
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// Scenarios from openspec/changes/add-minimap/specs/platform-shells/spec.md,
// Requirement: Minimap redraws by layer.

private let shipID = EntityID(raw: 900)

private final class Flag: @unchecked Sendable {
    var isSet = false
}

/// A model showing a forest with one ship, and the world behind it.
@MainActor
private func makeModel() -> (MinimapModel, World) {
    var world = World.fixtureWithTerrain(width: 20, height: 20, fill: .forest, seed: 1)
    world.ships[shipID] = Ship(
        id: shipID,
        position: Fixed2D(x: Fixed(raw: Fixed.scale * 5), y: Fixed(raw: Fixed.scale * 5)),
        heading: .zero,
        routeID: nil,
        waypointIdx: 0,
        cargo: [:],
        state: .idle,
        shipClass: .default
    )
    let model = MinimapModel()
    model.apply(world.snapshot())
    return (model, world)
}

/// Ticks past the markers' cadence, then hands the model the world.
@MainActor
private func refresh(_ model: MinimapModel, from world: inout World) {
    for _ in 0 ..< MinimapModel.markerInterval {
        world.tick()
    }
    model.apply(world.snapshot())
}

/// The layers whose body read something `change` then changes, which is
/// what makes SwiftUI draw them again.
@MainActor
private func layersRedrawn(_ model: MinimapModel, by change: () -> Void) -> Set<String> {
    let flags = ["terrain": Flag(), "buildings": Flag(), "ships": Flag(), "camera": Flag()]
    func track(_ name: String, _ body: () -> some View) {
        let flag = flags[name]
        withObservationTracking { _ = body() } onChange: { flag?.isSet = true }
    }
    track("terrain") { MinimapTerrainLayer(model: model).body }
    track("buildings") { MinimapBuildingsLayer(model: model).body }
    track("ships") { MinimapShipsLayer(model: model).body }
    track("camera") { MinimapCameraLayer(model: model, worldViewSize: CGSize(width: 800, height: 600)).body }
    change()
    return Set(flags.filter(\.value.isSet).keys)
}

@MainActor
@Test("scenario: A sailing ship redraws only the ships")
func scenarioASailingShipRedrawsOnlyTheShips() {
    var (model, world) = makeModel()
    let redrawn = layersRedrawn(model) {
        world.ships[shipID]?.position = Fixed2D(x: Fixed(raw: Fixed.scale * 6), y: Fixed(raw: Fixed.scale * 5))
        refresh(model, from: &world)
    }
    #expect(redrawn == ["ships"])
}

@MainActor
@Test("scenario: A camera move redraws only the camera frame")
func scenarioACameraMoveRedrawsOnlyTheCameraFrame() {
    let (model, _) = makeModel()
    let redrawn = layersRedrawn(model) {
        model.camera = Camera(centerX: 3, centerY: 4, zoom: 1)
    }
    #expect(redrawn == ["camera"])
}

@MainActor
@Test("scenario: A new building redraws the buildings")
func scenarioANewBuildingRedrawsTheBuildings() {
    var (model, world) = makeModel()
    let redrawn = layersRedrawn(model) {
        let id = EntityID(raw: 901)
        world.buildings[id] = Building(id: id, kind: .house, anchor: TileCoordinate(x: 2, y: 2), state: .operational)
        refresh(model, from: &world)
    }
    #expect(redrawn == ["buildings"])
}

@MainActor
@Test("scenario: A felled forest redraws only the terrain")
func scenarioAFelledForestRedrawsOnlyTheTerrain() {
    var (model, world) = makeModel()
    let redrawn = layersRedrawn(model) {
        world.terrainGrid[21] = .grass
        refresh(model, from: &world)
    }
    #expect(redrawn == ["terrain"])
}

@Test("A ship's dot sits on its projected position", arguments: [
    (CGSize(width: 240, height: 120), 2.0),
    (CGSize(width: 144, height: 72), 1.5)
])
func shipDotPosition(size: CGSize, radius: Double) {
    let projection = MinimapProjection(mapWidth: 40, mapHeight: 20, size: size)
    let ship = MinimapShipDot(x: 12.5, y: 7.25, colour: MinimapPalette.player)
    let dot = MinimapShipsLayer.dot(ship, projection: projection)
    #expect(dot.center == projection.point(tileX: 12.5, tileY: 7.25))
    #expect(dot.radius == radius)
}

@Test("The camera frame's four edges cover its projected rectangle")
func cameraFrameEdges() {
    let projection = MinimapProjection(mapWidth: 40, mapHeight: 40, size: CGSize(width: 160, height: 80))
    let camera = Camera(centerX: 20, centerY: 20, zoom: 1)
    let edges = MinimapCameraLayer.edges(camera: camera, viewSize: CGSize(width: 640, height: 320), projection: projection)
    // The rectangle of "scenario: Camera frame", stroked 1.5 points wide.
    #expect(edges == [
        CGRect(x: 59.25, y: 30.25, width: 41.5, height: 1.5),
        CGRect(x: 59.25, y: 50.25, width: 41.5, height: 1.5),
        CGRect(x: 59.25, y: 31.75, width: 1.5, height: 18.5),
        CGRect(x: 99.25, y: 31.75, width: 1.5, height: 18.5)
    ])
}

@Test("A camera wider than the map draws its frame at the map's edge")
func cameraFrameClampsToTheMap() {
    let projection = MinimapProjection(mapWidth: 40, mapHeight: 40, size: CGSize(width: 160, height: 80))
    let camera = Camera(centerX: 20, centerY: 20, zoom: 1)
    let edges = MinimapCameraLayer.edges(camera: camera, viewSize: CGSize(width: 6400, height: 3200), projection: projection)
    #expect(edges.reduce(CGRect.null) { $0.union($1) } == CGRect(x: 0, y: 0, width: 160, height: 80))
}

private func luminance(_ colour: MinimapRGBA) -> Double {
    let linear = [colour.red, colour.green, colour.blue].map { channel -> Double in
        let value = Double(channel) / 255
        return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
    }
    return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
}

private func contrast(_ first: MinimapRGBA, _ second: MinimapRGBA) -> Double {
    let values = [luminance(first), luminance(second)].sorted()
    return (values[1] + 0.05) / (values[0] + 0.05)
}

@Test("scenario: the view frame stands out on every ground", arguments: [Season.summer, .winter])
func theViewFrameStandsOutOnEveryGround(season: Season) {
    let white = MinimapRGBA(hex: "#FFFFFF")
    let outline = MinimapPalette.frameOutline
    #expect(contrast(white, outline) >= 3)
    for terrain in [TerrainType.water, .beach, .grass, .forest, .mountain] {
        let ground = MinimapPalette.colour(for: terrain, in: season)
        #expect(max(contrast(white, ground), contrast(outline, ground)) >= 3, "\(terrain)")
    }
}

@Test("scenario: the outline reads on snow, where white does not")
func theOutlineReadsOnSnow() {
    let snow = MinimapPalette.colour(for: .grass, in: .winter)
    #expect(contrast(MinimapRGBA(hex: "#FFFFFF"), snow) < 3)
    #expect(contrast(MinimapPalette.frameOutline, snow) >= 3)
}

/// The rendered colour at `point` of a camera layer 160 by 80 points.
@MainActor
private func cameraLayerPixel(_ image: CGImage, at point: CGPoint, scale: CGFloat) throws -> MinimapRGBA {
    let pixel = try #require(image.cropping(to: CGRect(x: point.x * scale, y: point.y * scale, width: 1, height: 1)))
    var bytes = [UInt8](repeating: 0, count: 4)
    let context = try #require(CGContext(
        data: &bytes, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
        space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ))
    context.draw(pixel, in: CGRect(x: 0, y: 0, width: 1, height: 1))
    return MinimapRGBA(red: bytes[0], green: bytes[1], blue: bytes[2], alpha: bytes[3])
}

@MainActor
@Test("scenario: a dark line runs along both sides of the view frame")
func aDarkLineRunsAlongBothSidesOfTheViewFrame() throws {
    let model = MinimapModel()
    model.apply(World.fixtureWithTerrain(width: 40, height: 40, fill: .grass, seed: 1).snapshot())
    model.camera = Camera(centerX: 20, centerY: 20, zoom: 1)
    let layer = MinimapCameraLayer(model: model, worldViewSize: CGSize(width: 640, height: 320))
    let renderer = ImageRenderer(content: layer.frame(width: 160, height: 80))
    renderer.scale = 4
    let image = try #require(renderer.cgImage)
    // The left bar of the frame runs from x 59.25 to 60.75.
    let across = try [58.75, 60, 61.25, 70].map { try cameraLayerPixel(image, at: CGPoint(x: $0, y: 40), scale: 4) }
    #expect(across[0].alpha == 255 && contrast(across[0], MinimapRGBA(hex: "#FFFFFF")) >= 3, "outside")
    #expect(across[1] == MinimapRGBA(hex: "#FFFFFF"), "the frame itself")
    #expect(across[2].alpha == 255 && contrast(across[2], MinimapRGBA(hex: "#FFFFFF")) >= 3, "inside")
    #expect(across[3].alpha == 0, "the map shows through")
    // Where two bars meet, the white frame stays whole.
    #expect(try cameraLayerPixel(image, at: CGPoint(x: 60, y: 31), scale: 4) == MinimapRGBA(hex: "#FFFFFF"))
}
