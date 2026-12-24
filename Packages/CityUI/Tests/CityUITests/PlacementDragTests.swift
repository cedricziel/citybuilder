import CoreGraphics
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// Placing by finger on the iPhone. Spec: `platform-shells` / Dragging a pending building,
// A drag from an arrow pans, The map follows a nudged building, Confirming a building out
// of view shows it first.

private struct Phone: CustomTestStringConvertible {
    let size: CGSize
    let insets: EdgeInsets

    var testDescription: String {
        "\(Int(size.width))×\(Int(size.height))"
    }

    var screen: HUDScreen {
        HUDScreen(size: size, insets: insets, layout: HUDLayout.make(size: size, idiom: .phone))
    }

    init(_ width: CGFloat, _ height: CGFloat, top: CGFloat = 0, side: CGFloat = 0, bottom: CGFloat = 0) {
        size = CGSize(width: width, height: height)
        insets = EdgeInsets(top: top, leading: side, bottom: bottom, trailing: side)
    }
}

private let small = Phone(375, 667, top: 20)
private let smallWide = Phone(667, 375)
private let phones = [small, Phone(402, 874, top: 62, bottom: 34), Phone(874, 402, side: 62, bottom: 21), smallWide]
private let slop: CGFloat = 10

private func tile(_ x: Int, _ y: Int) -> TileCoordinate {
    TileCoordinate(x: x, y: y)
}

/// A pending building as the iPhone shows it: the bar measured, the screen recorded.
@MainActor
private func makeSession(
    _ kind: BuildingKind = .lumberjackHut, at anchor: TileCoordinate = tile(10, 10), on phone: Phone = phones[1], zoom: Double = 1
) -> GameSession {
    var world = World.fixtureWithTerrain(width: 24, height: 24, fill: .grass, seed: 1)
    world.economy.balance = 100_000
    world.camera = Camera(centerX: Double(anchor.x) + 1, centerY: Double(anchor.y) + 1, zoom: zoom)
    let session = GameSession(world: world)
    session.confirmsBuildingPlacement = true
    session.beginPendingPlacement(kind: kind, at: anchor)
    session.hud.placementBarHeight = PlacementBarLayout.rowHeight
    session.keepGhostClearOfBar(on: phone.screen, animated: false)
    return session
}

@MainActor
private func point(_ tile: TileCoordinate, _ session: GameSession, _ phone: Phone = phones[1]) -> CGPoint {
    PlacementHUDLayout.viewPoint(forTile: tile, camera: session.world.camera, viewSize: phone.size)
}

/// The screen movement that crosses `dx` and `dy` tiles.
private func movement(dx: CGFloat, dy: CGFloat, zoom: CGFloat) -> CGSize {
    CGSize(width: (dx - dy) * 32 * zoom, height: (dx + dy) * 16 * zoom)
}

private func moved(_ point: CGPoint, by movement: CGSize) -> CGPoint {
    CGPoint(x: point.x + movement.width, y: point.y + movement.height)
}

/// One finger from `start`, read halfway and at the end, without lifting.
@MainActor
private func hold(_ session: GameSession, from start: CGPoint, by movement: CGSize) {
    session.mapDrag(from: start, to: moved(start, by: CGSize(width: movement.width / 2, height: movement.height / 2)), slop: slop)
    session.mapDrag(from: start, to: moved(start, by: movement), slop: slop)
}

/// Pans by hand so that the middle of the plot lands on `target`.
@MainActor
private func pan(_ session: GameSession, plotTo target: CGPoint, on phone: Phone) {
    let plot = session.plotFrame(viewSize: phone.size)
    session.handlePanDelta(deltaX: target.x - (plot?.midX ?? 0), deltaY: target.y - (plot?.midY ?? 0))
}

// MARK: - Dragging the building

@Test("scenario: a drag on the outline moves it", arguments: [0.55, 1, 2])
@MainActor
private func dragOnTheOutline(zoom: Double) {
    let session = makeSession(at: tile(3, 4), zoom: zoom)
    let camera = session.world.camera
    hold(session, from: point(tile(3, 4), session), by: movement(dx: 2, dy: 0, zoom: zoom))
    session.endDrag()
    #expect(session.pendingPlacement?.anchor == tile(5, 4))
    #expect(session.world.camera == camera)
    #expect(session.world.pendingCommands.isEmpty)
}

@Test("scenario: a drag beside the outline pans", arguments: [0.55, 1, 2])
@MainActor
private func dragBesideTheOutline(zoom: Double) {
    let session = makeSession(zoom: zoom)
    let camera = session.world.camera
    hold(session, from: point(tile(5, 10), session), by: CGSize(width: 40, height: 30))
    session.endDrag()
    #expect(session.world.camera != camera)
    #expect(session.pendingPlacement?.anchor == tile(10, 10))
}

@Test("a finger 22 points from the plot's middle takes a building too small to hit", arguments: [(20.0, true), (24.0, false)])
@MainActor
private func dragNearTheMiddle(distance: Double, takes: Bool) throws {
    let session = makeSession(zoom: 0.25)
    let plot = try #require(session.plotFrame(viewSize: phones[1].size))
    session.mapDrag(from: CGPoint(x: plot.midX - distance, y: plot.midY), to: CGPoint(x: plot.midX + 40, y: plot.midY), slop: slop)
    #expect(session.isCarryingBuilding == takes)
}

@Test("the building keeps its distance to the finger, and stops at the map's edge while sliding along it")
@MainActor
private func dragToTheEdge() {
    let session = makeSession()
    let footprint = BuildingCatalog.spec(for: .lumberjackHut).footprint
    // Down and right of the anchor: the far corner of the plot.
    let start = point(tile(10 + footprint.width - 1, 10 + footprint.height - 1), session)
    hold(session, from: start, by: movement(dx: 1, dy: 1, zoom: 1))
    #expect(session.pendingPlacement?.anchor == tile(11, 11))
    session.mapDrag(from: start, to: moved(start, by: movement(dx: 40, dy: 2, zoom: 1)), slop: slop)
    #expect(session.pendingPlacement?.anchor == tile(24 - footprint.width, 12))
}

@Test("a pinch during a drag puts the building back and only zooms")
@MainActor
private func dragThenPinch() {
    let session = makeSession()
    let start = point(tile(10, 10), session)
    hold(session, from: start, by: movement(dx: 3, dy: 0, zoom: 1))
    let camera = session.world.camera
    session.pinch(to: 1.5, from: CGPoint(x: 201, y: 437), in: phones[1].size)
    #expect(session.pendingPlacement?.anchor == tile(10, 10))
    session.mapDrag(from: start, to: moved(start, by: movement(dx: 5, dy: 0, zoom: 1)), slop: slop)
    #expect(session.pendingPlacement?.anchor == tile(10, 10))
    #expect(session.world.camera.zoom == 1.5)
    #expect(session.world.camera.centerX == camera.centerX)
    #expect(session.world.camera.centerY == camera.centerY)
    // The pinch is over and one finger stays down: it neither carries nor pans.
    session.lastMagnification = 1
    session.mapDrag(from: start, to: moved(start, by: movement(dx: 6, dy: 0, zoom: 1)), slop: slop)
    #expect(session.pendingPlacement?.anchor == tile(10, 10))
    #expect(session.world.camera.centerX == camera.centerX)
}

@Test("the map holds still while the building is carried, and clears the bar once the finger lifts")
@MainActor
private func dragIntoTheBar() {
    let session = makeSession()
    let camera = session.world.camera
    hold(session, from: point(tile(10, 10), session), by: movement(dx: 11, dy: 11, zoom: 1))
    session.keepGhostClearOfBar(on: phones[1].screen, animated: false)
    #expect(session.world.camera == camera)
    session.endDrag()
    #expect(session.world.camera != camera)
    #expect(!session.isPlotHidden)
    #expect(session.pendingPlacement?.anchor == tile(21, 21))
}

@Test("a drag that takes the building stops a glide")
@MainActor
private func dragDuringAGlide() {
    let session = makeSession()
    session.centerCamera(onX: 2, y: 2, animated: true)
    hold(session, from: point(tile(10, 10), session), by: movement(dx: 1, dy: 0, zoom: 1))
    #expect(session.cameraGlide == nil)
    #expect(session.isCarryingBuilding)
}

@Test("away from the iPhone's bar a drag on the building pans")
@MainActor
private func dragWithoutTheBar() {
    let session = makeSession()
    session.cancelPendingPlacement()
    session.beginPendingPlacement(kind: .lumberjackHut, at: tile(10, 10))
    let camera = session.world.camera
    hold(session, from: point(tile(10, 10), session), by: movement(dx: 2, dy: 0, zoom: 1))
    #expect(session.pendingPlacement?.anchor == tile(10, 10))
    #expect(session.world.camera != camera)
}

// MARK: - Arrows

@Test("scenario: dragging from an arrow")
@MainActor
private func dragFromAnArrow() throws {
    let session = makeSession()
    let camera = session.world.camera
    var arrows = ArrowHold()
    session.panFromArrow(by: CGSize(width: 30, height: 0), slop: slop)
    session.panFromArrow(by: CGSize(width: 60, height: 0), slop: slop)
    // The arrow moved with the map, so its button fires as the finger lifts.
    try arrows.nudge(.se, on: #require(session.placementHUD), at: .zero, camera: camera, viewSize: phones[1].size)
    session.endDrag()
    #expect(session.pendingPlacement?.anchor == tile(10, 10))
    // 60 points less the 10 that could still have been a tap.
    let shift = GameSession.cameraDelta(forScreenDelta: CGSize(width: 50, height: 0), zoom: 1)
    #expect(session.world.camera.centerX == camera.centerX + shift.x)
    #expect(session.world.camera.centerY == camera.centerY + shift.y)
}

@Test("scenario: a short wobble still nudges")
@MainActor
private func wobbleOnAnArrow() throws {
    let session = makeSession()
    let camera = session.world.camera
    var arrows = ArrowHold()
    session.panFromArrow(by: CGSize(width: 5, height: 0), slop: slop)
    #expect(session.world.camera == camera)
    try arrows.nudge(.se, on: #require(session.placementHUD), at: .zero, camera: camera, viewSize: phones[1].size)
    #expect(session.pendingPlacement?.anchor == tile(11, 10))
}

@Test("scenario: nudging toward the edge of the screen", arguments: phones, NudgeDirection.allCases)
@MainActor
private func nudgeToTheEdge(phone: Phone, direction: NudgeDirection) throws {
    let session = makeSession(.warehouse, on: phone)
    var arrows = ArrowHold()
    var expected = tile(10, 10)
    for _ in 0 ..< 9 {
        let hud = try #require(session.placementHUD)
        arrows.nudge(direction, on: hud, at: .zero, camera: session.settledCamera, viewSize: phone.size)
        session.keepGhostClearOfBar(on: phone.screen, animated: false)
        expected = tile(expected.x + direction.tileOffset.dx, expected.y + direction.tileOffset.dy)
        #expect(session.pendingPlacement?.anchor == expected)
        let plot = try #require(session.plotFrame(viewSize: phone.size)).insetBy(dx: 0.5, dy: 0.5)
        let free = PlacementBarLayout.freeArea(on: phone.screen, showsMinimap: false)
        #expect(free.contains(plot), "\(plot) in \(free)")
        #expect(!plot.intersects(PlacementBarLayout.frame(on: phone.screen, height: PlacementBarLayout.rowHeight)))
    }
}

@Test("a pan by hand stays, and nothing brings the building back but a nudge or the check")
@MainActor
private func panStays() {
    let session = makeSession()
    pan(session, plotTo: CGPoint(x: 200, y: -100), on: phones[1])
    let camera = session.world.camera
    session.keepGhostClearOfBar(on: phones[1].screen, animated: false)
    #expect(session.world.camera == camera)
    #expect(session.isPlotHidden)
}

// MARK: - The check

@Test("scenario: the first check brings the building back", arguments: phones)
@MainActor
private func firstCheck(phone: Phone) {
    for target in [CGPoint(x: phone.size.width - 80, y: phone.size.height - 30), CGPoint(x: -60, y: 100)] {
        let session = makeSession(on: phone)
        pan(session, plotTo: target, on: phone)
        #expect(session.isPlotHidden)
        session.confirmFromPlacementBar(now: Date().addingTimeInterval(1))
        #expect(!session.isPlotHidden)
        #expect(session.pendingPlacement?.anchor == tile(10, 10))
        #expect(session.world.pendingCommands.isEmpty)
    }
}

@Test("scenario: the second check builds")
@MainActor
private func secondCheck() {
    let session = makeSession()
    pan(session, plotTo: CGPoint(x: 200, y: 900), on: phones[1])
    session.confirmFromPlacementBar(now: Date().addingTimeInterval(1))
    session.confirmFromPlacementBar(now: Date().addingTimeInterval(2))
    #expect(session.world.pendingCommands == [.place(.lumberjackHut, at: tile(10, 10))])
}

@Test("a plot whose middle shows builds on the first check, and VoiceOver's Place builds wherever it is")
@MainActor
private func checkAtOnce() {
    let edge = makeSession()
    pan(edge, plotTo: CGPoint(x: 10, y: 400), on: phones[1])
    #expect(!edge.isPlotHidden)
    edge.confirmFromPlacementBar(now: Date().addingTimeInterval(1))
    #expect(edge.world.pendingCommands.count == 1)

    let gone = makeSession()
    pan(gone, plotTo: CGPoint(x: -200, y: 400), on: phones[1])
    gone.confirmFromPlacementBar(now: Date().addingTimeInterval(1), showsFirst: false)
    #expect(gone.world.pendingCommands.count == 1)
}

@Test(
    "the largest plot at zoom 4 on a small phone never needs three taps",
    arguments: [small, smallWide], [(-900.0, 0.0), (900, 0), (0, -900), (0, 900), (600, 300)]
)
@MainActor
private func largestPlot(phone: Phone, offset: (Double, Double)) {
    let session = makeSession(.warehouse, on: phone, zoom: Camera.maxZoom)
    pan(session, plotTo: CGPoint(x: offset.0, y: offset.1), on: phone)
    session.confirmFromPlacementBar(now: Date().addingTimeInterval(1))
    #expect(!session.isPlotHidden)
}

@Test("the second check builds although the map's limit keeps the building out of view")
@MainActor
private func checkAtTheMapsLimit() {
    let session = makeSession(at: tile(22, 22), zoom: Camera.minZoom)
    pan(session, plotTo: CGPoint(x: 200, y: 900), on: phones[1])
    session.confirmFromPlacementBar(now: Date().addingTimeInterval(1))
    session.confirmFromPlacementBar(now: Date().addingTimeInterval(2))
    #expect(session.world.pendingCommands == [.place(.lumberjackHut, at: tile(22, 22))])
}
