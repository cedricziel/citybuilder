#if canImport(AppKit)
import AppKit
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// Spec `platform-shells`: "A banner from the top lies over a list with buttons". A port's card has
// buttons that act at once, so a banner must not move its rows. MarketPanelViewTests has the market.

/// A scrolling list as it shows: its top on screen and how far it is scrolled.
private struct CalloutList: Equatable {
    let top, offset: CGFloat
}

private extension CalloutHost {
    /// A port that brings goods home: its card's list has buttons.
    init(portOn phone: CalloutPhone) throws {
        let town = PortTown()
        town.store(12, .hops)
        town.store(20, .wood)
        town.session.selectedTile = PortTown.colonyPortSpot
        try self.init(session: town.session, size: phone.size, isExpanded: true, scale: 2, phone: phone.insets)
    }

    var list: CalloutList? {
        scrollView(in: host).map {
            CalloutList(top: $0.convert($0.bounds, to: host).minY, offset: $0.contentView.bounds.minY)
        }
    }
}

@MainActor
@Test(
    "scenario: a banner from the top leaves a list with buttons where it is", .closesWindows,
    arguments: CalloutPhone.all
)
func bannerLeavesAListWithButtons(phone: CalloutPhone) throws {
    try Language.$scoped.withValue(.de) {
        let card = try CalloutHost(portOn: phone)
        let opened = card.buttons(issue: nil)
        let top = card.record.card.minY
        let list = try #require(card.list, "no scrolling list")
        #expect(card.buttons(issue: nil, banner: .ending(top + 40)) == opened)
        let frame = try #require(card.session.hud.messageBanner?.frame)
        #expect(frame.maxY > top, "the banner at \(frame) stops over the card at \(top)")
        #expect(card.record.card.minY == top, "the card under the banner")
        #expect(card.list == list)
        #expect(card.buttons(issue: nil) == opened)
        #expect(card.list == list)
    }
}

@MainActor
@Test(
    "scenario: a list with buttons opened under a banner stays when the banner leaves", .closesWindows,
    arguments: CalloutPhone.all
)
func listOpenedUnderABannerStays(phone: CalloutPhone) throws {
    try Language.$scoped.withValue(.de) {
        let card = try CalloutHost(portOn: phone)
        let opened = card.buttons(issue: nil, banner: topBanner(phone))
        let top = card.record.card.minY
        let list = try #require(card.list, "no scrolling list")
        #expect(card.buttons(issue: nil) == opened)
        #expect(card.record.card.minY == top, "the card grew over where the banner was")
        #expect(card.list == list)
    }
}

@Test("a list with buttons is not shortened for a banner over it, unless the banner reaches the footer")
func aListWithButtonsStaysUnderABanner() {
    let room = { (height: CGFloat) in
        calloutHeldRoom(under: CGRect(x: 0, y: 120, width: 386, height: height), keepsList: true)
    }
    #expect(room(80).maxHeight == 350)
    #expect(room(310).area == CGRect(x: 0, y: 436, width: 386, height: 264))
}

/// A hosting view that keeps itself keeps its game ticking, which slows every later test.
@MainActor
@Test("a closed callout host lets go of its game", .closesWindows)
func closedCalloutHostLetsGoOfItsGame() {
    weak var session: GameSession?
    autoreleasepool {
        let card = CalloutHost(size: CGSize(width: 375, height: 667), row: 0, isExpanded: false, scale: 2)
        _ = card.buttons(issue: nil)
        session = card.session
        card.window.contentView = nil
    }
    #expect(session == nil)
}
#endif
