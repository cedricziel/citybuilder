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
