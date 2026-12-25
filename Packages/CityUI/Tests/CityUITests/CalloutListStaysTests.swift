#if canImport(AppKit)
import AppKit
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// Spec `platform-shells`: "A banner from the top lies over a list with buttons". The town center's
// market and a port's card have buttons that act at once, so a banner must not move their rows.

/// A scrolling list as it shows: its top on screen and how far it is scrolled.
private struct CalloutList: Equatable {
    let top, offset: CGFloat
}

private extension CalloutHost {
    init(_ kind: ListCard, on phone: CalloutPhone) throws {
        try self.init(session: kind.session(), size: phone.size, isExpanded: true, scale: 2, phone: phone.insets)
    }

    var list: CalloutList? {
        scrollView(in: host).map {
            CalloutList(top: $0.convert($0.bounds, to: host).minY, offset: $0.contentView.bounds.minY)
        }
    }
}

/// A card with buttons in its list: the town center's market, or a port that brings goods home.
enum ListCard: CaseIterable, Sendable {
    case market, port

    @MainActor
    func session() throws -> GameSession {
        switch self {
        case .port:
            let town = PortTown()
            town.store(12, .hops)
            town.store(20, .wood)
            town.session.selectedTile = PortTown.colonyPortSpot
            return town.session
        case .market:
            return try marketSession { world, center in
                world.camera.centerX = Double(world.buildings[center]?.anchor.x ?? 0)
                world.camera.centerY = Double(world.buildings[center]?.anchor.y ?? 0)
            }.0
        }
    }
}

@MainActor
@Test(
    "scenario: a banner from the top leaves a list with buttons where it is",
    arguments: CalloutPhone.all, ListCard.allCases
)
func bannerLeavesAListWithButtons(phone: CalloutPhone, kind: ListCard) throws {
    try Language.$scoped.withValue(.de) {
        let card = try CalloutHost(kind, on: phone)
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
    "scenario: a list with buttons opened under a banner stays when the banner leaves",
    arguments: CalloutPhone.all, ListCard.allCases
)
func listOpenedUnderABannerStays(phone: CalloutPhone, kind: ListCard) throws {
    try Language.$scoped.withValue(.de) {
        let card = try CalloutHost(kind, on: phone)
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
#endif
