import CityCore
import SwiftUI
import Testing
@testable import CityUI

/// Nothing in the HUD may be wider than the screen: what is too wide pushes
/// the whole layout, More and Demolish with it, off the right edge.
@MainActor
struct HUDWidthTests {
    /// iPhone widths in portrait, from the SE up.
    nonisolated static let phoneWidths: [CGFloat] = [375, 393, 402, 430]

    private func phone(_ width: CGFloat) -> HUDLayout {
        HUDLayout.make(size: CGSize(width: width, height: width * 1.8), idiom: .phone)
    }

    @Test("an open stocks tray and the First steps capsule fit side by side", arguments: phoneWidths)
    func trayLeavesRoomForTheCapsule(width: CGFloat) {
        let layout = phone(width)
        let hudWidth = width - 2 * layout.margin
        let column = MinimapLayout.trayColumnWidth(hudWidth: hudWidth, layout: layout, showsMinimap: false, showsFirstSteps: true)
        let columns = StocksTrayLayout.columns(fitting: column, isPhone: true, chips: 18)
        #expect(columns == 2)
        #expect(StocksTrayLayout.width(columns: columns) + 8 + FirstStepsCardView.trayCapsuleWidth <= hudWidth)
    }

    @Test("without the capsule the tray keeps its three columns", arguments: phoneWidths)
    func trayUsesTheWholeWidthWithoutTheCapsule(width: CGFloat) {
        let layout = phone(width)
        let column = MinimapLayout.trayColumnWidth(hudWidth: width - 2 * layout.margin, layout: layout, showsMinimap: false)
        #expect(StocksTrayLayout.columns(fitting: column, isPhone: true, chips: 18) == 3)
    }

    @Test("opening the tray collapses the First steps card, and expanding the card closes the tray")
    func trayAndExpandedCardNeverShowTogether() {
        let hud = HUDViewModel()
        hud.expandFirstSteps()
        hud.toggleStocksTray()
        #expect(hud.isStocksTrayOpen)
        #expect(!hud.isFirstStepsExpanded)
        hud.expandFirstSteps()
        #expect(hud.isFirstStepsExpanded)
        #expect(!hud.isStocksTrayOpen)
    }

    #if canImport(AppKit)
    @Test("six-digit money leaves More on screen", arguments: phoneWidths)
    func statusPillGivesWayToMore(width: CGFloat) {
        let session = GameSession(world: World.fixtureWithTerrain(width: 12, height: 12, fill: .grass, seed: 1))
        let island = IslandSummary(
            id: 1, name: "Ravenshore", bounds: TileBoundingBox(minX: 0, minY: 0, maxX: 4, maxY: 4), stockpile: [:], capacity: [:]
        )
        let hud = HUDViewModel(money: 999_085, currentIsland: island)
        let layout = phone(width)
        let hudWidth = width - 2 * layout.margin
        let bar = FoldedTopBar(
            pill: StatusPillView(hud: hud, session: session, layout: layout) {},
            more: Color.clear.frame(width: 44, height: 44)
        )
        let size = NSHostingController(rootView: bar).sizeThatFits(in: CGSize(width: hudWidth, height: 200))
        #expect(size.width <= hudWidth)
    }
    #endif
}
