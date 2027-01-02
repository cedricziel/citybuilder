#if canImport(AppKit)
import AppKit
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// Spec: `platform-shells` / A building's card stands by its building.

/// A town whose First steps card is open, with a house drawn at `point` and selected.
@MainActor
private func selectHouse(
    at point: CGPoint, on screen: PadScreen, adding more: (inout World) -> Void = { _ in }
) -> GameSession {
    let house = TileCoordinate(x: 14, y: 14)
    var world = town([.farm])
    insert(.house, at: house, in: &world)
    more(&world)
    let session = GameSession(world: world)
    session.tickTimer?.invalidate()
    session.adopt(screen.layout)
    session.hud.expandFirstSteps()
    let shift = CGSize(width: point.x - screen.size.width / 2, height: point.y - screen.size.height / 2)
    let move = GameSession.cameraDelta(forScreenDelta: shift, zoom: session.camera.zoom)
    // A house covers two tiles each way: its middle is half a tile past its anchor.
    session.centerCamera(onX: Double(house.x) + 0.5 + move.x, y: Double(house.y) + 0.5 + move.y, animated: false)
    session.selectedTile = house
    return session
}

/// How far `point` is from the nearest edge of `frame`.
private func distance(from point: CGPoint, to frame: CGRect) -> CGFloat {
    hypot(max(frame.minX - point.x, point.x - frame.maxX, 0), max(frame.minY - point.y, point.y - frame.maxY, 0))
}

private struct Held: CustomTestStringConvertible, Sendable {
    let screen: PadScreen
    let house: CGPoint
    let language: Language

    var testDescription: String {
        "\(screen.name), \(language.rawValue)"
    }
}

/// The house stands under the card of the right column. In German on a landscape iPad that card
/// leaves too little below it, which `aCardThatDoesNotFitStaysWhole` covers.
private let underTheGuide = Language.shipped.map { Held(screen: .portrait, house: CGPoint(x: 720, y: 760), language: $0) }
    + [Held(screen: .landscape, house: CGPoint(x: 1100, y: 540), language: .en)]

@MainActor
@Test("scenario: a house under the First steps card", .closesWindows, arguments: underTheGuide)
private func aHouseUnderTheGuideKeepsItsCard(held: Held) throws {
    try Language.$scoped.withValue(held.language) {
        let session = selectHouse(at: held.house, on: held.screen)
        let (frames, window) = showPad(session, on: held.screen)
        defer { window.close() }
        try keepShot(#require(window.contentView as? NSHostingView<AnyView>), "card-\(held.screen.name)-\(held.language.rawValue)")
        try #require(frames.guide.height > 0 && frames.card.height > 0, "\(frames.card) \(frames.guide)")
        #expect(frames.guide.maxY < held.house.y - 32, "the house is not under the guide: \(frames.guide)")
        // The house's half width and the gap beside it.
        #expect(distance(from: held.house, to: frames.card) <= 96, "house \(held.house), card \(frames.card)")
        #expect(!frames.card.intersects(frames.guide), "\(frames.card) \(frames.guide)")
    }
}

/// The card doesn't start to scroll to stand by its house: it keeps left of the column instead.
@MainActor
@Test("a card that doesn't fit under the First steps card stays whole", .closesWindows)
func aCardThatDoesNotFitStaysWhole() throws {
    try Language.$scoped.withValue(.de) {
        let session = selectHouse(at: CGPoint(x: 1100, y: 540), on: .landscape)
        let (frames, window) = showPad(session, on: .landscape)
        defer { window.close() }
        try #require(frames.guide.height > 0 && frames.card.height > 0)
        #expect(frames.card.maxX <= frames.guide.minX, "\(frames.card) \(frames.guide)")
    }
}

/// A card under the guide scrolls for a warning that comes later, rather than leave for another side.
@MainActor
@Test("a warning leaves a card under the First steps card where it is", .closesWindows)
func aWarningLeavesTheCardUnderTheGuide() throws {
    try Language.$scoped.withValue(.de) {
        var road: EntityID?
        let street = TileCoordinate(x: 13, y: 14)
        let session = selectHouse(at: CGPoint(x: 1100, y: 540), on: .landscape) {
            road = insert(.road, at: street, in: &$0)
            $0.roadGraph.addRoad(at: street)
            insert(.townCenter, at: TileCoordinate(x: 10, y: 13), in: &$0)
        }
        let (frames, window) = showPad(session, on: .landscape)
        defer { window.close() }
        let opened = frames.card
        try #require(session.inspector.problem == nil)
        try #require(opened.minY >= frames.guide.maxY, "not under the guide: \(opened) \(frames.guide)")

        try session.world.buildings[#require(road)] = nil
        session.world.occupiedTiles[street] = nil
        session.world.roadGraph.removeRoad(at: street)
        try #require(session.inspector.problem != nil)
        settlePad(frames, window, session)
        #expect(frames.card.minX == opened.minX && frames.card.maxY == opened.maxY, "\(frames.card) after \(opened)")
    }
}

/// Details makes the card longer than the room under the guide.
@MainActor
@Test("Details under the First steps card opens left of its column", .closesWindows)
func detailsKeepTheirHeight() throws {
    let session = selectHouse(at: CGPoint(x: 1100, y: 540), on: .landscape)
    let (frames, window) = showPad(session, on: .landscape, isExpanded: true)
    defer { window.close() }
    try #require(frames.guide.height > 0 && frames.card.height > 0)
    #expect(frames.card.maxX <= frames.guide.minX, "\(frames.card) \(frames.guide)")
}

/// A narrow window folds the guide into its capsule, so no column is kept.
@MainActor
@Test(
    "in a narrow window the card stands by its house", .closesWindows,
    arguments: [(PadScreen.half, CGPoint(x: 420, y: 760)), (PadScreen.narrow, CGPoint(x: 250, y: 760))], Language.shipped
)
func aNarrowWindowKeepsTheCardByItsHouse(held: (screen: PadScreen, house: CGPoint), language: Language) throws {
    try Language.$scoped.withValue(language) {
        let session = selectHouse(at: held.house, on: held.screen)
        session.hud.foldFirstSteps()
        let (frames, window) = showPad(session, on: held.screen)
        defer { window.close() }
        try #require(frames.card.height > 0)
        #expect(distance(from: held.house, to: frames.card) <= 96, "house \(held.house), card \(frames.card)")
    }
}

/// Above the card's lower edge the column stays the card's: the building's card keeps left of it.
@MainActor
@Test("a house beside the First steps card keeps its card out of the column", .closesWindows)
func aHouseBesideTheGuideStaysClear() throws {
    let session = selectHouse(at: CGPoint(x: 470, y: 330), on: .portrait)
    let (frames, window) = showPad(session, on: .portrait)
    defer { window.close() }
    try #require(frames.guide.height > 0 && frames.card.height > 0)
    #expect(frames.card.maxX <= frames.guide.minX, "\(frames.card) \(frames.guide)")
}
#endif
