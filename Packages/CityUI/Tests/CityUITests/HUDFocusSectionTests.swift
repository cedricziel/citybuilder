import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// Where the HUD's focus sections stand on Apple TV. Spec: `tv-remote-controls` / Play/Pause moves
// focus between map and HUD.
#if canImport(AppKit)

private final class Sections {
    var frames: [HUDFocusSection: CGRect] = [:]
}

private let screen = CGSize(width: 1920, height: 1080)
private let layout = HUDLayout.make(size: screen, idiom: .tv)
private let size = CGSize(width: screen.width - layout.margin * 2, height: screen.height - layout.margin * 2)

/// The frames of the focus sections in `view`, laid out in a HUD of `size`.
@MainActor
private func focusSections(of view: some View) -> [HUDFocusSection: CGRect] {
    let sections = Sections()
    let host = NSHostingView(
        rootView: view.frame(width: size.width, height: size.height)
            .onPreferenceChange(HUDFocusSectionFramesKey.self) { sections.frames = $0 }
    )
    host.frame = CGRect(origin: .zero, size: size)
    host.layoutSubtreeIfNeeded()
    RunLoop.main.run(until: Date().addingTimeInterval(0.05))
    return sections.frames
}

/// Up only finds the bar when the rail's section stands wholly under it, and Up from the building's
/// card on the right only does when the section stays out from under the card.
@MainActor
@Test("scenario: up from the build rail reaches the top bar", arguments: [nil] + BuildCategory.allCases)
func railSectionStandsUnderTheTopBar(drawer: BuildCategory?) throws {
    let session = GameSession(world: World.newGame(layout: .archipelago, seed: 0))
    if let drawer {
        session.buildRail.toggle(drawer)
    }
    let controls = ZStack {
        CityRootView(session: session).buildControls(layout: layout, railInset: layout.railInset, worldViewSize: screen)
    }
    let section = try #require(focusSections(of: controls)[.buildRail])
    #expect(section.minY >= layout.controlHeight + 8, "\(section)")
    #expect(section.maxX < size.width / 2, "\(section)")
    // The rail stays where it was, halfway down the screen.
    #expect(abs(section.midY - size.height / 2) <= 1, "\(section)")
}

/// The HUD lies over the building's card, and the remote cannot reach what a focus section covers.
@MainActor
@Test("scenario: the remote walks the market in a building's card", arguments: [false, true])
func leftColumnSectionStaysOffTheCard(showsCard: Bool) throws {
    let session = GameSession(world: World.newGame(layout: .archipelago, seed: 0))
    if showsCard {
        session.selectedTile = try #require(session.world.buildings.values.first).anchor
    }
    let hud = CityRootView(session: session).hudLayer(layout: layout, hudWidth: size.width, worldViewSize: screen, insets: EdgeInsets())
    let section = try #require(focusSections(of: hud)[.leftColumn])
    if showsCard {
        #expect(section.height < layout.controlHeight * 2, "\(section)")
    } else {
        // Without a card it reaches down the screen, so that the remote finds the event chip.
        #expect(section.maxY > size.height * 0.9, "\(section)")
    }
}
#endif
