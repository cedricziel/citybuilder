import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// An iPad window narrower than the build controls (#585). Spec: `platform-shells` / Build categories,
// rail and drawers.

#if canImport(AppKit)
/// A 375 pt window, and what its two 16 pt margins leave.
private let narrowWindow = CGSize(width: 375, height: 834)
private let narrow: CGFloat = 343
/// iPad mini and 11-inch in portrait, less the margins.
private let portraitWidths: [CGFloat] = [712, 802]

/// The width a view takes when offered `width`.
@MainActor
private func width(_ view: some View, offered: CGFloat) -> CGFloat {
    NSHostingController(rootView: view).sizeThatFits(in: CGSize(width: offered, height: 1000)).width
}

@MainActor
private func newSession() -> GameSession {
    let world = World.newGame(layout: .archipelago, seed: 0)
    let session = GameSession(world: world)
    session.hud.apply(world.snapshot())
    return session
}

/// The dock and, per category, the open drawer, each offered `available`.
@MainActor
private func buildControlWidths(window: CGSize, available: CGFloat) -> (dock: CGFloat, drawers: [CGFloat]) {
    let session = newSession()
    let layout = HUDLayout.make(size: window, idiom: .pad)
    let dock = width(BuildRailView(session: session, rail: .constant(session.buildRail), layout: layout), offered: available)
    let drawers = BuildCategory.allCases.map { category in
        var rail = session.buildRail
        rail.toggle(category)
        return width(
            BuildDrawerView(session: session, rail: .constant(rail), layout: layout, availableWidth: available), offered: available
        )
    }
    return (dock, drawers)
}

@Test("scenario: a narrow window keeps the build controls inside", arguments: Language.shipped)
@MainActor
private func narrowWindowHoldsTheBuildControls(language: Language) {
    Language.$scoped.withValue(language) {
        let widths = buildControlWidths(window: narrowWindow, available: narrow)
        #expect(widths.dock <= narrow)
        for drawer in widths.drawers {
            #expect(drawer <= narrow, "drawer \(drawer)")
        }
    }
}

@Test("scenario: build controls keep their size where they fit", arguments: portraitWidths)
@MainActor
private func wideEnoughKeepsSizes(available: CGFloat) {
    let widths = buildControlWidths(window: CGSize(width: available + 32, height: 1133), available: available)
    // Five 76 pt entries, and four 92 pt tiles.
    #expect(widths.dock == 403)
    #expect(widths.drawers == [406, 406, 406])
}

/// The top bar still runs over at this width (#585), so it bounds the HUD until it fits.
@Test("the HUD hands the drawer its width", arguments: Language.shipped)
@MainActor
private func hudHandsTheDrawerItsWidth(language: Language) {
    Language.$scoped.withValue(language) {
        let session = newSession()
        session.buildRail.toggle(.town)
        let layout = HUDLayout.make(size: narrowWindow, idiom: .pad)
        let pill = width(StatusPillView(hud: session.hud, session: session, layout: layout) {}, offered: narrow)
        let hud = CityRootView(session: session).hudLayer(
            layout: layout, hudWidth: narrow, worldViewSize: narrowWindow, insets: EdgeInsets()
        )
        #expect(width(hud, offered: narrow) <= max(narrow, pill))
    }
}
#endif
