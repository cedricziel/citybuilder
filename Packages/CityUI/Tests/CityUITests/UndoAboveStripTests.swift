import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// The undo button sits directly above the tool strip on every screen.
// Spec: `platform-shells` / Tool strip.
#if canImport(AppKit)

/// The widths the bottom stack gets, from an SE held sideways with the build
/// tray and the minimap taking their share to an iPad.
struct StackRoom: CustomTestStringConvertible, Sendable {
    let name: String
    let screen: CGSize
    let idiom: HUDIdiom
    var hasTray = false

    var testDescription: String {
        name
    }

    @MainActor
    var layout: HUDLayout {
        HUDLayout.make(size: screen, idiom: idiom)
    }

    @MainActor
    var width: CGFloat {
        let rail = layout.placement == .leftRail
        let tray = BuildTrayLayout.columnInset(layout: layout, isOpen: hasTray, screenWidth: screen.width)
        let minimap = rail ? MinimapLayout.cardSize(for: layout).width + 8 : 0
        return screen.width - 2 * layout.margin - (rail ? layout.railInset : 0) - tray - minimap
    }

    static let cramped = StackRoom(
        name: "SE sideways, tray open", screen: CGSize(width: 667, height: 375), idiom: .phone, hasTray: true
    )
    static let all = [
        cramped,
        StackRoom(name: "SE upright", screen: CGSize(width: 375, height: 667), idiom: .phone),
        StackRoom(name: "iPad 11-inch sideways", screen: CGSize(width: 1180, height: 820), idiom: .pad),
        StackRoom(name: "iPad 11-inch upright", screen: CGSize(width: 820, height: 1180), idiom: .pad)
    ]
}

private final class Panels {
    var frames: [CGRect] = []
}

@MainActor
private func armedSession(_ kind: BuildingKind, _ room: StackRoom) -> GameSession {
    var world = World.fixtureWithTerrain(width: 24, height: 24, fill: .grass, seed: 1)
    world.camera = Camera(centerX: 12, centerY: 12, zoom: 1)
    world.economy.balance = 100_000
    world.testMaterialCredits = [.wood: 99, .planks: 99, .iron: 99]
    let session = GameSession(world: world)
    session.showsPhonePanels = room.idiom == .phone
    session.undoIdiom = room.idiom
    session.confirmsBuildingPlacement = false
    session.selectTool(.place(kind))
    return session
}

@MainActor
private func place(_ session: GameSession) {
    session.handleTap(at: TileCoordinate(x: 3, y: 3))
    session.step()
}

/// The bottom stack's height, and the frame of the undo button in it.
@MainActor
private func stack(_ session: GameSession, _ room: StackRoom) -> (height: CGFloat, pill: CGRect?) {
    let content = CityRootView(session: session).bottomStack(layout: room.layout)
    let panels = Panels()
    let height = NSHostingView(rootView: content.frame(width: room.width).fixedSize(horizontal: false, vertical: true))
        .fittingSize.height
    let host = NSHostingView(rootView: content.frame(width: room.width, height: height)
        .onPreferenceChange(HUDPanelFramesKey.self) { panels.frames = $0 })
    host.frame = CGRect(x: 0, y: 0, width: room.width, height: height)
    host.layoutSubtreeIfNeeded()
    RunLoop.main.run(until: Date().addingTimeInterval(0.05))
    return (height, session.visibleUndoPill == nil ? nil : panels.frames.first)
}

@MainActor
private func stripHeight(_ session: GameSession, _ room: StackRoom) -> CGFloat {
    let strip = ToolStripView(session: session, idiom: room.idiom).frame(width: room.width)
    return NSHostingView(rootView: strip.fixedSize(horizontal: false, vertical: true)).fittingSize.height
}

@MainActor
@Test("the undo button sits directly above the strip, which stays put", arguments: StackRoom.all, [Language.de, .en])
func undoSitsAboveTheStrip(_ room: StackRoom, language: Language) throws {
    try Language.$scoped.withValue(language) {
        for kind in [BuildingKind.house, .lumberjackHut, .granary] {
            let session = armedSession(kind, room)
            let before = stack(session, room).height
            place(session)
            let after = stack(session, room)
            let pill = try #require(after.pill, "\(kind) offers no undo")
            let strip = stripHeight(session, room)
            #expect(after.height == before + 8 + pill.height, "\(kind): \(before) then \(after.height)")
            #expect(pill.maxY == after.height - strip - 8, "\(kind): \(pill)")
            #expect(abs(pill.midX - room.width / 2) < 1, "\(kind): \(pill)")
            #expect(pill.minX >= 0 && pill.maxX <= room.width, "\(kind): \(pill)")
        }
    }
}

/// Both banners the stack can hold at once.
@MainActor
private func showBanners(_ session: GameSession) {
    session.hud.showRejection(GameText.string("tool.positionPlace"), now: .now)
    session.homeRoutes.banner = RouteBanner(
        title: GameText.string("banner.order.lapsed.title.crown"),
        text: GameText.string("banner.order.lapsed.text"), undo: nil, ship: nil
    )
}

@MainActor
@Test("banners go above the undo button, and all of it fits an SE held sideways", arguments: [Language.de, .en])
func bannersGoAboveTheUndo(language: Language) throws {
    try Language.$scoped.withValue(language) {
        let room = StackRoom.cramped
        let session = armedSession(.granary, room)
        place(session)
        let plain = stack(session, room)
        showBanners(session)
        let shown = stack(session, room)
        let pill = try #require(shown.pill)
        #expect(shown.height > plain.height)
        #expect(pill.maxY == shown.height - stripHeight(session, room) - 8)
        // Under the status row and the First steps capsule.
        let top = room.layout.margin + room.layout.controlHeight + 8 + 44 + 8
        #expect(shown.height <= room.screen.height - room.layout.margin - top, "\(shown.height) points")
    }
}
#endif
