import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// Where the build rail's focus section stands on Apple TV. Spec: `tv-remote-controls` / Play/Pause
// moves focus between map and HUD.
#if canImport(AppKit)

private final class Section {
    var frame = CGRect.zero
}

private let screen = CGSize(width: 1920, height: 1080)

/// The rail's focus section, in a HUD of `size`.
@MainActor
private func railSection(drawer: BuildCategory?, layout: HUDLayout, size: CGSize) -> CGRect {
    let session = GameSession(world: World.newGame(layout: .archipelago, seed: 0))
    if let drawer {
        session.buildRail.toggle(drawer)
    }
    let section = Section()
    let controls = ZStack {
        CityRootView(session: session).buildControls(layout: layout, railInset: layout.railInset, worldViewSize: screen)
    }
    let host = NSHostingView(
        rootView: controls.frame(width: size.width, height: size.height)
            .onPreferenceChange(BuildRailFocusFrameKey.self) { section.frame = $0 }
    )
    host.frame = CGRect(origin: .zero, size: size)
    host.layoutSubtreeIfNeeded()
    RunLoop.main.run(until: Date().addingTimeInterval(0.05))
    return section.frame
}

/// Up only finds the bar when the rail's section stands wholly under it, and Up from the building's
/// card on the right only does when the section stays out from under the card.
@MainActor
@Test("scenario: up from the build rail reaches the top bar", arguments: [nil] + BuildCategory.allCases)
func railSectionStandsUnderTheTopBar(drawer: BuildCategory?) {
    let layout = HUDLayout.make(size: screen, idiom: .tv)
    let size = CGSize(width: screen.width - layout.margin * 2, height: screen.height - layout.margin * 2)
    let section = railSection(drawer: drawer, layout: layout, size: size)
    #expect(section.minY >= layout.controlHeight + 8, "\(section)")
    #expect(section.maxX < size.width / 2, "\(section)")
    // The rail stays where it was, halfway down the screen.
    #expect(abs(section.midY - size.height / 2) <= 1, "\(section)")
}
#endif
