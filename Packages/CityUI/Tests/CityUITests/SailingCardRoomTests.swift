import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

/// The sailing card takes First steps' place, so the HUD makes the same room
/// for it. Spec: `platform-shells` / Sailing steps.
@MainActor
struct SailingCardRoomTests {
    private let upright = HUDLayout.make(size: CGSize(width: 375, height: 667), idiom: .phone)
    private let landscape = HUDLayout.make(size: CGSize(width: 667, height: 375), idiom: .phone)

    /// An island game on an iPhone, the card open.
    private func town() -> PortTown {
        let town = PortTown.islandGame()
        town.session.showsPhonePanels = true
        town.session.step()
        town.session.showSailingSteps()
        return town
    }

    private func root(_ town: PortTown) -> CityRootView {
        CityRootView(session: town.session, pauseMenu: nil) { EmptyView() }
    }

    @Test("the minimap steps aside for the open sailing card")
    func minimapStepsAside() {
        let town = town()
        #expect(town.session.sailingCard != nil)
        #expect(root(town).minimapStepsAside(layout: landscape))
        town.session.hud.collapseFirstSteps()
        #expect(!root(town).minimapStepsAside(layout: landscape))
    }

    @Test("a notice goes under the sailing card on an upright iPhone")
    func noticeGoesUnder() {
        #expect(root(town()).noticeGoesUnderGuide(layout: upright))
    }

    @Test("the open sailing card leaves no room for a notice beside it")
    func noRoomBeside() {
        let town = town()
        #expect(!root(town).bannerFitsColumn(layout: upright, hudWidth: 500))
        town.session.hud.collapseFirstSteps()
        #expect(root(town).bannerFitsColumn(layout: upright, hudWidth: 500))
    }

    @Test("the touch hint waits while the sailing card is open")
    func touchHintWaits() {
        let town = town()
        #expect(town.session.hidesTouchHint)
        town.session.hud.collapseFirstSteps()
        #expect(!town.session.hidesTouchHint)
    }

    @Test("the event chip closes the sailing card and shows the warning")
    func eventChipClosesTheCard() {
        let town = town()
        town.session.world.seasonalEvents.warned = SeasonalEventOnset(event: .fire, season: .autumn)
        town.session.replaySeasonalWarning(animated: false)
        #expect(!town.session.hud.isFirstStepsExpanded)
        #expect(town.session.banner?.title == "Dry autumn ahead")
    }
}
