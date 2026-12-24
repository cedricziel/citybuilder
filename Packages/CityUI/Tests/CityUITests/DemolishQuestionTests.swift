import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// The iPhone asks where its thumb bar is. Spec: `platform-shells` / Demolish asks first.

private let portrait = HUDScreen(
    size: CGSize(width: 375, height: 667), insets: EdgeInsets(top: 20, leading: 0, bottom: 0, trailing: 0),
    layout: .make(size: CGSize(width: 375, height: 667), idiom: .phone)
)
private let landscape = HUDScreen(
    size: CGSize(width: 667, height: 375), insets: EdgeInsets(),
    layout: .make(size: CGSize(width: 667, height: 375), idiom: .phone)
)
private let cardHeight: CGFloat = 150

/// An iPhone session with a road on every one of `tiles`, its camera on (32, 32).
@MainActor
private func session(roads tiles: [TileCoordinate], onPhone: Bool = true) -> GameSession {
    var world = World.fixtureWithTerrain(width: 64, height: 64, fill: .grass, seed: 1)
    for tile in tiles {
        placeOperational(.road, at: tile, in: &world)
    }
    let session = GameSession(world: world)
    session.showsPhonePanels = onPhone
    session.centerCamera(onX: 32, y: 32, animated: false)
    return session
}

@MainActor
private func frames(of tiles: [TileCoordinate], in session: GameSession, on screen: HUDScreen) -> [CGRect] {
    tiles.map {
        PlacementHUDLayout.plotFrame(
            anchor: $0, footprint: Footprint(width: 1, height: 1), camera: session.settledCamera, viewSize: screen.size
        )
    }
}

/// Tiles one below the other on screen, `rows` rows of 32 points under the middle.
private func column(_ rows: ClosedRange<Int>) -> [TileCoordinate] {
    rows.map { TileCoordinate(x: 32 + $0, y: 32 + $0) }
}

@MainActor
@Test("scenario: the marked tiles stay clear of the question", arguments: [(portrait, 7 ... 9), (landscape, 2 ... 4)])
private func markedTilesStayClear(screen: HUDScreen, rows: ClosedRange<Int>) {
    let tiles = column(rows)
    let session = session(roads: tiles)
    let card = PlacementBarLayout.frame(on: screen, height: cardHeight)
    session.requestDemolish(roads: tiles)
    #expect(frames(of: tiles, in: session, on: screen).contains { $0.intersects(card) }, "the fixture marks under the card")

    session.keepMarkedTilesClear(on: screen, cardHeight: cardHeight, animated: false)

    for frame in frames(of: tiles, in: session, on: screen) {
        #expect(!frame.intersects(card), "\(frame) under \(card)")
        #expect(CGRect(origin: .zero, size: screen.size).contains(frame), "\(frame)")
    }
}

@MainActor
@Test("a stretch taller than the free screen keeps its last tile in view")
private func longStretchKeepsItsLastTile() throws {
    let tiles = column(-8 ... 9)
    let session = session(roads: tiles)
    session.requestDemolish(roads: tiles)

    session.keepMarkedTilesClear(on: portrait, cardHeight: cardHeight, animated: false)

    let last = try #require(frames(of: tiles, in: session, on: portrait).last)
    #expect(!last.intersects(PlacementBarLayout.frame(on: portrait, height: cardHeight)), "\(last)")
    #expect(last.minY > portrait.insets.top, "\(last)")
}

@MainActor
@Test("a question that covers nothing leaves the map where it is")
private func clearTilesDoNotMoveTheMap() {
    let tiles = column(-2 ... -1)
    let session = session(roads: tiles)
    session.requestDemolish(roads: tiles)
    let before = session.settledCamera

    session.keepMarkedTilesClear(on: portrait, cardHeight: cardHeight, animated: false)

    #expect(session.settledCamera == before)
}

@MainActor
@Test("scenario: the iphone asks where the thumb bar was", arguments: [true, false])
private func onlyTheIPhoneAsksInTheBar(onPhone: Bool) {
    let tiles = column(0 ... 1)
    let session = session(roads: tiles, onPhone: onPhone)
    #expect(!session.asksDemolishInBar)

    session.requestDemolish(roads: tiles)

    #expect(session.asksDemolishInBar == onPhone)
    // The taps a swap ignores: the card takes the thumb bar's place.
    #expect((session.hud.barsSwappedAt != nil) == onPhone)
    session.hud.barsSwappedAt = nil
    session.cancelDemolish()
    #expect(!session.asksDemolishInBar)
    #expect((session.hud.barsSwappedAt != nil) == onPhone)
}
