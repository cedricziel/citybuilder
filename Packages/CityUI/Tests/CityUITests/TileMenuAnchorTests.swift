#if canImport(AppKit)
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

private final class Recorder {
    var frame: CGRect?
}

/// Where the view that the tile menu hangs on lands on an 800 by 600 screen.
@MainActor
private func anchor(_ session: GameSession) -> CGRect? {
    let record = Recorder()
    let view = TileMenuAnchor(session: session) {
        Color.clear.onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { record.frame = $0 }
    }
    let host = NSHostingView(rootView: view.frame(width: 800, height: 600))
    host.frame = CGRect(x: 0, y: 0, width: 800, height: 600)
    host.layoutSubtreeIfNeeded()
    RunLoop.current.run(until: Date().addingTimeInterval(0.1))
    return record.frame
}

/// A popover opens at the view it hangs on, so on an iPad the menu opens at the
/// pressed tile, not in the screen's corner (#788).
@MainActor
@Test("scenario: the tile menu opens at the pressed tile")
func tileMenuHangsOnThePressedTile() throws {
    var world = World.newGame(layout: .singleIsland, seed: 0, rivals: false)
    world.camera = Camera(centerX: 10, centerY: 10, zoom: 1)
    let session = GameSession(world: world)
    session.tileMenuRequest = TileMenuRequest(tile: TileCoordinate(x: 12, y: 10))

    let frame = try #require(anchor(session))

    let tile = PlacementHUDLayout.viewPoint(
        forTile: TileCoordinate(x: 12, y: 10), camera: world.camera, viewSize: CGSize(width: 800, height: 600)
    )
    #expect(abs(frame.midX - tile.x) < 1)
    #expect(abs(frame.midY - tile.y) < 1)
    #expect(frame.width <= 2)
}

/// Why the building's card has no "Actions" button: all the menu could do there is Demolish.
@MainActor
@Test("scenario: the menu of an occupied tile offers no build", arguments: BuildingKind.allCases)
func occupiedTileOffersNoBuild(kind: BuildingKind) {
    var (world, _) = marketStrip()
    let tile = TileCoordinate(x: 6, y: 4)
    placeOperational(kind, at: tile, in: &world)
    let session = GameSession(world: world)

    let offered = session.tileMenuViewModel(for: tile).items.filter {
        if case .build(_, enabled: true, _) = $0 { true } else { false }
    }

    #expect(offered.isEmpty)
}
#endif
