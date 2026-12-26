import Foundation
import Testing
@testable import CityCore
@testable import CityUI

// Spec: `platform-shells` / A note waits for the open guide card. On a layout that folds the
// guide into a capsule, the opened card takes the room a note would stand in.

enum OpenGuide: String, CaseIterable {
    case firstSteps = "First steps"
    case sailing = "Set sail"
    case goal = "Next goal: Merchants"
}

private let upright = HUDLayout.make(size: CGSize(width: 375, height: 667), idiom: .phone)

/// An island game with a family's question up and the guide folded.
@MainActor
private func town(_ guide: OpenGuide, on layout: HUDLayout) -> PortTown {
    let town = PortTown.islandGame()
    town.session.adopt(layout)
    town.askForLuxury()
    switch guide {
    case .firstSteps: break
    case .sailing: town.session.showSailingSteps()
    case .goal:
        town.session.isFirstStepsDone = true
        town.session.refreshFirstSteps()
    }
    town.session.hud.collapseFirstSteps()
    return town
}

@MainActor
@Test("a note waits for the open guide card and then has its full time", arguments: OpenGuide.allCases)
func aNoteWaitsForTheOpenCard(guide: OpenGuide) throws {
    let town = town(guide, on: upright)
    #expect(town.session.guideCard?.title == guide.rawValue)
    // The capsule holds nothing back.
    let note = try #require(town.session.shownNote)

    town.session.expandFirstSteps()
    #expect(town.session.shownNote == nil)
    town.fire(BannerCountdown.lifetime * 2)

    // Also in a paused game it is there as soon as the card is closed.
    town.session.isPaused = true
    town.session.hud.foldFirstSteps()
    town.fire(1)
    #expect(town.session.shownNote == note)

    town.session.isPaused = false
    town.fire(BannerCountdown.lifetime - 1)
    #expect(town.session.shownNote == note)
    town.fire(1)
    #expect(town.session.shownNote != note)
}

@MainActor
@Test("a wide screen's card holds no note back", arguments: OpenGuide.allCases, [HUDIdiom.pad, .mac])
func aWideScreensCardHoldsNothing(guide: OpenGuide, idiom: HUDIdiom) {
    let town = town(guide, on: HUDLayout.make(size: CGSize(width: 1180, height: 820), idiom: idiom))
    town.session.expandFirstSteps()
    town.fire(1)

    #expect(town.session.guideCard?.title == guide.rawValue)
    #expect(town.session.shownNote != nil)
}

@MainActor
@Test("a hidden guide holds no note back")
func aHiddenGuideHoldsNothing() {
    let town = town(.firstSteps, on: upright)
    town.session.hideFirstSteps()
    town.session.expandFirstSteps()
    town.fire(1)

    #expect(town.session.guideCard == nil)
    #expect(town.session.shownNote != nil)
}
