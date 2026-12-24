import CoreGraphics
import Foundation
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// The iPhone's placement bar. Spec: `platform-shells` / Placement bar on iPhone,
// `rendering-2_5d` / Placement HUD.

private struct Phone: CustomTestStringConvertible {
    let size: CGSize
    let insets: EdgeInsets

    var testDescription: String {
        "\(Int(size.width))×\(Int(size.height))"
    }

    var layout: HUDLayout {
        HUDLayout.make(size: size, idiom: .phone)
    }

    var screen: HUDScreen {
        HUDScreen(size: size, insets: insets, layout: layout)
    }

    var safeArea: CGRect {
        CGRect(
            x: insets.leading, y: insets.top,
            width: size.width - insets.leading - insets.trailing,
            height: size.height - insets.top - insets.bottom
        )
    }

    init(_ width: CGFloat, _ height: CGFloat, top: CGFloat = 0, side: CGFloat = 0, bottom: CGFloat = 0) {
        size = CGSize(width: width, height: height)
        insets = EdgeInsets(top: top, leading: side, bottom: bottom, trailing: side)
    }
}

private let phones = [
    Phone(375, 667, top: 20),
    Phone(402, 874, top: 62, bottom: 34),
    Phone(874, 402, side: 62, bottom: 21),
    Phone(667, 375)
]

@MainActor
private func makeSession(money: Int64 = 100_000) -> GameSession {
    var world = World.fixtureWithTerrain(width: 24, height: 24, fill: .grass, seed: 1)
    world.economy.balance = money
    world.camera = Camera(centerX: 12, centerY: 12, zoom: 1)
    let session = GameSession(world: world)
    session.confirmsBuildingPlacement = true
    return session
}

private func tile(_ x: Int, _ y: Int) -> TileCoordinate {
    TileCoordinate(x: x, y: y)
}

// MARK: - Layout

@Test("the bar sits at the bottom inside the safe area, full width in portrait and trailing in landscape", arguments: phones)
private func barFrame(phone: Phone) {
    let bar = PlacementBarLayout.frame(on: phone.screen, height: 90)
    #expect(phone.safeArea.contains(bar))
    #expect(bar.maxY == phone.safeArea.maxY - 8)
    #expect(bar.maxX == phone.safeArea.maxX - 8)
    switch phone.layout.placement {
    case .bottomDock: #expect(bar.minX == phone.safeArea.minX + 8)
    case .leftRail: #expect(bar.width == PlacementBarLayout.landscapeWidth)
    }
}

/// The bar as SwiftUI lays it out, `width` points wide.
@MainActor
private func barSize(reason: String?, name: String = "House", price: String = "$50", width: CGFloat) -> CGSize {
    let content = PlacementBarContent(kind: .house, name: name, price: price, materials: [], reason: reason)
    let renderer = ImageRenderer(content: PlacementBarView(content: content, confirm: {}, cancel: {}, chooseAnother: {})
        .frame(width: width))
    return renderer.cgImage.map { CGSize(width: $0.width, height: $0.height) } ?? .zero
}

@Test("scenario: the buttons stay put when the reason appears", arguments: phones)
@MainActor
private func barButtons(phone: Phone) {
    let width = PlacementBarLayout.frame(on: phone.screen, height: 64).width
    // The row keeps its height and the bar is anchored below, so the reason only adds on top.
    #expect(barSize(reason: nil, width: width).height == PlacementBarLayout.rowHeight)
    #expect(barSize(reason: "Tile occupied", width: width).height >= PlacementBarLayout.rowHeight + PlacementBarLayout.reasonHeight)
    for button in [PlacementBarLayout.cancelSize, PlacementBarLayout.confirmSize] {
        #expect(button.width >= 44 && button.height >= 44)
    }
}

@Test("a long name and a six-figure price keep the row at 375 points")
@MainActor
private func barFitsLongText() {
    let size = barSize(reason: nil, name: "Schiffswerft und Handelskontor am Hafen", price: "$999,085", width: 359)
    #expect(size == CGSize(width: 359, height: PlacementBarLayout.rowHeight))
}

// MARK: - Content and refusal reasons

@Test("a fine site shows the name, price and materials without a reason")
@MainActor
private func barContentOnAFineSite() {
    let session = makeSession()
    session.selectTool(.place(.house))
    session.handleTap(at: tile(5, 5))
    let bar = session.placementBar
    #expect(bar?.name == "House")
    #expect(bar?.price == "$50")
    #expect(bar?.materials.map(\.text) == ["4 planks"])
    #expect(bar?.materials.map(\.isShort) == [false])
    #expect(bar?.reason == nil)
}

@Test("scenario: missing materials read as have of need")
@MainActor
private func barShowsMissingMaterials() {
    let session = makeSession()
    session.world.testMaterialCredits = [:]
    session.beginPendingPlacement(kind: .warehouse, at: tile(5, 5))
    let bar = session.placementBar
    #expect(bar?.materials.map(\.good) == [.wood, .planks].sorted { Good.allCases.firstIndex(of: $0)! < Good.allCases.firstIndex(of: $1)! })
    #expect(bar?.materials.allSatisfy(\.isShort) == true)
    #expect(bar?.materials.first { $0.good == .planks }?.text == "0 of 6")
    #expect(bar?.reason?.hasPrefix("Needs") == true)
    #expect(GameText.string("placement.bar.have", 4, 6, in: .de) == "4 von 6")
}

@Test("each refusal shows its reason on the bar")
@MainActor
private func barRefusalReasons() {
    let poor = makeSession(money: 0)
    poor.beginPendingPlacement(kind: .lumberjackHut, at: tile(5, 5))
    #expect(poor.placementBar?.reason == GameText.string("placement.noMoney"))

    let session = makeSession()
    session.beginPendingPlacement(kind: .lumberjackHut, at: tile(23, 23))
    #expect(session.placementBar?.reason == GameText.string("placement.outOfBounds"))
    session.world.enqueue(.place(.road, at: tile(5, 5)))
    _ = session.world.tick()
    session.beginPendingPlacement(kind: .lumberjackHut, at: tile(5, 5))
    #expect(session.placementBar?.reason == GameText.string("placement.occupied"))
}

@Test("scenario: confirm on a refused site keeps the ghost")
@MainActor
private func barConfirmOnARefusedSite() {
    let session = makeSession(money: 0)
    session.beginPendingPlacement(kind: .lumberjackHut, at: tile(5, 5))
    session.confirmFromPlacementBar(now: Date().addingTimeInterval(1))
    #expect(session.pendingPlacement != nil)
    #expect(session.world.pendingCommands.isEmpty)
    #expect(session.hud.rejectionMessage(at: Date()) == GameText.string("placement.noMoney"))
}

@Test("the refusal message leaves with the ghost it was about")
@MainActor
private func barRefusalLeavesWithTheGhost() {
    let session = makeSession(money: 0)
    session.beginPendingPlacement(kind: .lumberjackHut, at: tile(5, 5))
    session.confirmFromPlacementBar(now: Date().addingTimeInterval(1))
    session.cancelFromPlacementBar(now: Date().addingTimeInterval(1))
    #expect(session.pendingPlacement == nil)
    #expect(session.hud.rejectionMessage(at: Date()) == nil)
}

// MARK: - The 0.35 s guard

@Test("scenario: a second tap right after the swap does nothing")
@MainActor
private func barGuardOnAppear() throws {
    let session = makeSession()
    session.selectTool(.place(.lumberjackHut))
    session.handleTap(at: tile(5, 5))
    let appeared = try #require(session.hud.barsSwappedAt)
    session.confirmFromPlacementBar(now: appeared.addingTimeInterval(0.34))
    session.cancelFromPlacementBar(now: appeared.addingTimeInterval(0.34))
    #expect(session.pendingPlacement != nil)
    #expect(session.world.pendingCommands.isEmpty)
    session.confirmFromPlacementBar(now: appeared.addingTimeInterval(0.36))
    #expect(session.pendingPlacement == nil)
    #expect(session.world.pendingCommands == [.place(.lumberjackHut, at: tile(5, 5))])
    #expect(session.selectedTool == .place(.lumberjackHut))
}

@Test("leaving the bar starts the guard again, and moving the ghost does not")
@MainActor
private func barGuardOnSwapBack() throws {
    let session = makeSession()
    session.beginPendingPlacement(kind: .lumberjackHut, at: tile(5, 5))
    let appeared = try #require(session.hud.barsSwappedAt)
    session.beginPendingPlacement(kind: .lumberjackHut, at: tile(6, 6))
    session.nudgePendingPlacement(.se)
    #expect(session.hud.barsSwappedAt == appeared)
    session.cancelFromPlacementBar(now: appeared.addingTimeInterval(1))
    let left = try #require(session.hud.barsSwappedAt)
    #expect(left > appeared)
    #expect(!BarSwapGuard.accepts(tapAt: left.addingTimeInterval(0.2), swappedAt: left))
    #expect(BarSwapGuard.accepts(tapAt: left.addingTimeInterval(0.35), swappedAt: left))
}

@Test("a ghost that goes away with its tool starts the guard again")
@MainActor
private func barGuardOnToolSwitch() throws {
    let session = makeSession()
    session.beginPendingPlacement(kind: .lumberjackHut, at: tile(5, 5))
    let appeared = try #require(session.hud.barsSwappedAt)
    session.selectTool(.inspect)
    #expect(session.pendingPlacement == nil)
    #expect(try #require(session.hud.barsSwappedAt) > appeared)
}

// MARK: - The ghost stays visible

private let reach = EdgeInsets(top: 60, leading: 97, bottom: 60, trailing: 97)

@Test("a ghost clear of the bar does not move the map", arguments: phones)
private func clearGhostStays(phone: Phone) {
    let bar = PlacementBarLayout.frame(on: phone.screen, height: 90)
    let shift = PlacementClearance.shift(
        ghost: CGPoint(x: phone.safeArea.midX, y: bar.minY - 8 - reach.bottom), reach: reach, bar: bar, topLimit: 0, leadingLimit: 0
    )
    #expect(shift == .zero)
}

@Test("a ghost under the bar moves clear of it, and stays on screen", arguments: phones)
private func coveredGhostMovesClear(phone: Phone) {
    let bar = PlacementBarLayout.frame(on: phone.screen, height: 90)
    let top = InspectorCalloutLayout.topBarBottom(topInset: phone.insets.top, layout: phone.layout)
    for ghost in [CGPoint(x: bar.midX, y: bar.midY), CGPoint(x: bar.maxX - 20, y: phone.size.height + 80)] {
        let shift = PlacementClearance.shift(ghost: ghost, reach: reach, bar: bar, topLimit: top, leadingLimit: phone.insets.leading)
        let moved = CGRect(
            x: ghost.x + shift.width - reach.leading, y: ghost.y + shift.height - reach.top,
            width: reach.leading + reach.trailing, height: reach.top + reach.bottom
        )
        #expect(!moved.intersects(bar), "ghost at \(ghost) still under the bar")
        #expect(moved.minY >= top)
    }
}

@Test("in landscape a ghost at the bar's edge moves sideways when that is shorter")
private func landscapeGhostMovesSideways() {
    let phone = phones[2]
    let bar = PlacementBarLayout.frame(on: phone.screen, height: 64)
    let shift = PlacementClearance.shift(
        ghost: CGPoint(x: bar.minX - reach.trailing, y: bar.midY), reach: reach, bar: bar, topLimit: 60, leadingLimit: 62
    )
    #expect(shift.height == 0)
    #expect(shift.width == -8)
}

@Test("a taller footprint and a closer zoom reach further below the anchor")
private func footprintReach() {
    let hut = PlacementClearance.reach(footprint: Footprint(width: 1, height: 1), zoom: 1)
    let warehouse = PlacementClearance.reach(footprint: Footprint(width: 3, height: 3), zoom: 2)
    #expect(hut.bottom >= PlacementHUDLayout.arrowOffset(for: .se).height + PlacementHUDLayout.buttonSize / 2)
    #expect(warehouse.bottom == 160)
    #expect(warehouse.trailing == 192)
}

@Test("scenario: the map moves a covered ghost above the bar", arguments: phones)
@MainActor
private func sessionKeepsTheGhostVisible(phone: Phone) throws {
    let session = makeSession()
    session.beginPendingPlacement(kind: .house, at: tile(18, 18))
    session.hud.placementBarHeight = 90
    session.keepGhostClearOfBar(on: phone.screen, animated: false)
    let bar = PlacementBarLayout.frame(on: phone.screen, height: 90)
    let anchor = try #require(session.pendingPlacement?.anchor)
    let ghost = PlacementHUDLayout.viewPoint(forTile: anchor, camera: session.world.camera, viewSize: phone.size)
    let footprint = BuildingCatalog.spec(for: .house).footprint
    let below = PlacementClearance.reach(footprint: footprint, zoom: 1).bottom
    #expect(!bar.contains(ghost))
    #expect(ghost.y + below <= bar.minY || ghost.x < bar.minX)
}

@Test("arrows are held above the bar only where it is under them")
private func arrowsBesideTheLandscapeBar() {
    let phone = phones[2]
    let bar = PlacementBarLayout.frame(on: phone.screen, height: 90)
    let beside = PlacementBarLayout.arrowInsets(on: phone.screen, showsMinimap: false, bar: bar, centerX: phone.insets.leading + 100)
    let above = PlacementBarLayout.arrowInsets(on: phone.screen, showsMinimap: false, bar: bar, centerX: bar.midX)
    #expect(beside.bottom == phone.insets.bottom)
    #expect(above.bottom == phone.size.height - bar.minY)
    #expect(beside.leading == phone.insets.leading)
}

@Test("the arrows alone keep inside the clear area without room for the old buttons")
private func arrowsWithoutActionRow() throws {
    let size = CGSize(width: 375, height: 667)
    let insets = EdgeInsets(top: 80, leading: 0, bottom: 100, trailing: 0)
    let controls = PlacementHUDLayout.controls(
        center: CGPoint(x: 180, y: 660), viewSize: size, insets: insets, reasonSize: nil, showsActionRow: false
    )
    let lowest = try #require(controls.arrows.values.map(\.y).max()) + PlacementHUDLayout.buttonSize / 2
    #expect(lowest == size.height - insets.bottom - PlacementHUDLayout.edgeMargin)
}

// MARK: - Rotation

private enum Edge: CaseIterable {
    case left, right, top, bottom

    /// A point well past this edge of a screen of `size`.
    func outside(_ size: CGSize) -> CGPoint {
        switch self {
        case .left: CGPoint(x: -80, y: size.height / 2)
        case .right: CGPoint(x: size.width + 80, y: size.height / 2)
        case .top: CGPoint(x: size.width / 2, y: -80)
        case .bottom: CGPoint(x: size.width / 2, y: size.height + 80)
        }
    }
}

/// Both rotations of the SE and of a current phone.
private let rotations = [(0, 3), (3, 0), (1, 2), (2, 1)].map { (from: phones[$0.0], to: phones[$0.1]) }

@MainActor
private func ghostPoint(_ session: GameSession, on phone: Phone) throws -> CGPoint {
    let anchor = try #require(session.pendingPlacement?.anchor)
    return PlacementHUDLayout.viewPoint(forTile: anchor, camera: session.world.camera, viewSize: phone.size)
}

/// Pans by hand until the ghost sits at `point` on `phone`.
@MainActor
private func pan(_ session: GameSession, ghostTo point: CGPoint, on phone: Phone) throws {
    let ghost = try ghostPoint(session, on: phone)
    session.handlePanDelta(deltaX: point.x - ghost.x, deltaY: point.y - ghost.y)
}

/// The ghost and its arrows lie below the top bar, inside the safe area and clear of the bar.
@MainActor
private func expectVisible(
    _ session: GameSession, on phone: Phone, barHeight: CGFloat, sourceLocation: SourceLocation = #_sourceLocation
) throws {
    let ghost = try ghostPoint(session, on: phone)
    let reach = PlacementClearance.reach(footprint: BuildingCatalog.spec(for: .house).footprint, zoom: 1)
    let group = CGRect(
        x: ghost.x - reach.leading, y: ghost.y - reach.top,
        width: reach.leading + reach.trailing, height: reach.top + reach.bottom
    )
    let top = InspectorCalloutLayout.topBarBottom(topInset: phone.insets.top, layout: phone.layout)
    let bar = PlacementBarLayout.frame(on: phone.screen, height: barHeight)
    #expect(phone.safeArea.contains(group), "off screen: \(group)", sourceLocation: sourceLocation)
    #expect(group.minY >= top, "under the top bar: \(group)", sourceLocation: sourceLocation)
    #expect(!group.intersects(bar), "under the bar: \(group)", sourceLocation: sourceLocation)
}

@MainActor
private func placing(on phone: Phone, at tile: TileCoordinate = tile(12, 12), barHeight: CGFloat = 90) -> GameSession {
    let session = makeSession()
    session.beginPendingPlacement(kind: .house, at: tile)
    session.hud.placementBarHeight = barHeight
    session.keepGhostClearOfBar(on: phone.screen, animated: false)
    return session
}

@Test("scenario: turning the phone brings a ghost back from any edge", arguments: 0 ..< rotations.count, Edge.allCases)
@MainActor
private func rotationBringsTheGhostBack(index: Int, edge: Edge) throws {
    let (from, to) = rotations[index]
    let session = placing(on: from)
    try pan(session, ghostTo: edge.outside(to.size), on: to)
    session.keepGhostClearOfBar(on: to.screen, animated: false)
    try expectVisible(session, on: to, barHeight: 90)
}

@Test("a bar that settles taller after the turn still leaves the ghost visible", arguments: 0 ..< rotations.count)
@MainActor
private func rotationThenTallerBar(index: Int) throws {
    let (from, to) = rotations[index]
    let session = placing(on: from, barHeight: 64)
    try pan(session, ghostTo: Edge.bottom.outside(to.size), on: to)
    session.keepGhostClearOfBar(on: to.screen, animated: false)
    session.hud.placementBarHeight = 110
    session.keepGhostClearOfBar(on: to.screen, animated: false)
    try expectVisible(session, on: to, barHeight: 110)
}

@Test("a ghost panned off screen by hand stays there until the phone turns", arguments: [Edge.left, .right, .top])
@MainActor
private func handPanStays(edge: Edge) throws {
    let phone = phones[0]
    let session = placing(on: phone)
    try pan(session, ghostTo: edge.outside(phone.size), on: phone)
    let camera = session.world.camera
    session.keepGhostClearOfBar(on: phone.screen, animated: false)
    #expect(session.world.camera == camera)
}

@Test("a placement started after a turn is not itself a turn")
@MainActor
private func nextPlacementDoesNotCountAsATurn() {
    let session = placing(on: phones[0])
    session.cancelPendingPlacement()
    session.beginPendingPlacement(kind: .house, at: tile(5, 12))
    let camera = session.world.camera
    session.keepGhostClearOfBar(on: phones[3].screen, animated: false)
    #expect(session.world.camera == camera)
}

@Test("a large plot zoomed in keeps its anchor visible after a turn on the SE")
@MainActor
private func zoomedPlotOnTheSE() throws {
    let phone = phones[3]
    let session = makeSession()
    session.world.camera.zoom = 4
    session.beginPendingPlacement(kind: .warehouse, at: tile(12, 12))
    session.hud.placementBarHeight = 90
    session.keepGhostClearOfBar(on: phones[0].screen, animated: false)
    try pan(session, ghostTo: Edge.bottom.outside(phone.size), on: phone)
    session.keepGhostClearOfBar(on: phone.screen, animated: false)
    let ghost = try ghostPoint(session, on: phone)
    #expect(ghost.y - PlacementHUDLayout.arrowReach.height >= InspectorCalloutLayout.topBarBottom(topInset: 0, layout: phone.layout))
    #expect(ghost.y + PlacementHUDLayout.arrowReach.height <= PlacementBarLayout.frame(on: phone.screen, height: 90).minY)
    #expect(phone.safeArea.contains(ghost))
}
