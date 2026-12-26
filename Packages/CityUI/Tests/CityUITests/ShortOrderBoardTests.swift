#if canImport(AppKit)
import AppKit
#endif
import CoreGraphics
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// The order board on a phone in landscape. Spec: `platform-shells` / Order board layout.

private struct Phone: CustomTestStringConvertible {
    let testDescription: String
    let size: CGSize
    let insets: EdgeInsets

    var layout: HUDLayout {
        HUDLayout.make(size: size, idiom: .phone)
    }

    func board(armed: Bool, minimap: Bool = false) -> CGRect? {
        OrderBoardLayout.frame(
            in: size, insets: insets, layout: layout, showsMinimap: minimap, showsFirstSteps: true,
            holdsToolStripRow: armed
        )
    }
}

private struct OfferCount {
    let offers: Int
    var en: String?
    var de: String?
}

private let phones = [
    Phone(testDescription: "iPhone SE", size: CGSize(width: 667, height: 375), insets: EdgeInsets()),
    Phone(
        testDescription: "iPhone 17", size: CGSize(width: 874, height: 402),
        insets: EdgeInsets(top: 0, leading: 62, bottom: 20, trailing: 62)
    )
]

@Test("scenario: the landscape phone's board reaches the bottom while no tool is armed", arguments: phones)
private func theBoardUsesTheToolStripsRow(phone: Phone) throws {
    let armed = try #require(phone.board(armed: true))
    let idle = try #require(phone.board(armed: false))
    #expect(idle.maxY == phone.size.height - phone.insets.bottom - phone.layout.margin)
    #expect(armed.maxY == idle.maxY - OrderBoardLayout.toolStripBand)
    #expect(idle.origin == armed.origin)
    // The minimap keeps its corner.
    #expect(phone.board(armed: false, minimap: true) == phone.board(armed: true, minimap: true))
}

@Test("iPad, Mac, portrait and Apple TV keep their board")
func otherScreensKeepTheirBoard() {
    let screens: [(CGSize, HUDIdiom)] = [
        (CGSize(width: 1180, height: 820), .pad), (CGSize(width: 820, height: 1180), .pad),
        (CGSize(width: 1280, height: 800), .mac), (CGSize(width: 375, height: 667), .phone),
        (CGSize(width: 1920, height: 1080), .tv)
    ]
    for (size, idiom) in screens {
        let layout = HUDLayout.make(size: size, idiom: idiom)
        #expect(!OrderBoardLayout.isShort(layout))
        func board(_ armed: Bool) -> CGRect? {
            OrderBoardLayout.frame(
                in: size, insets: EdgeInsets(), layout: layout, showsMinimap: false, showsFirstSteps: true,
                holdsToolStripRow: armed
            )
        }
        #expect(board(false) == board(true))
    }
    #expect(phones.allSatisfy { OrderBoardLayout.isShort($0.layout) })
}

#if canImport(AppKit)
/// An iPhone's point sizes, which a Mac's own text styles don't have.
private struct PhoneFonts {
    let title3: CGFloat, headline: CGFloat, caption: CGFloat, caption2: CGFloat, body: CGFloat

    static let standard = PhoneFonts(title3: 20, headline: 17, caption: 12, caption2: 11, body: 17)
    static let accessibility1 = PhoneFonts(title3: 34, headline: 28, caption: 22, caption2: 20, body: 28)
}

private func size(_ text: String, _ points: CGFloat) -> CGSize {
    (text as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: points, weight: .semibold)])
}

/// `platform-shells` / Order board layout: Accept and Decline stand in the visible part of the
/// list, measured from the card's own spacing and an iPhone's line heights.
@MainActor
@Test(
    "scenario: the first offer's buttons are in view", arguments: phones, [Language.en, .de]
)
private func theButtonsAreInView(phone: Phone, language: Language) throws {
    for (armed, isLarge) in [(false, false), (true, false), (false, true), (true, true)] {
        let fonts = isLarge ? PhoneFonts.accessibility1 : .standard
        let board = try #require(phone.board(armed: armed))
        // The header is the title, or the close button's glyph and padding where that is taller.
        let header = max(size("A", fonts.title3).height, 17 + 16)
        let list = board.height - 2 * ShortOrderBoard.padding - header - ShortOrderBoard.spacing
        let column = board.width - 2 * ShortOrderBoard.padding - 2 * 12
        let line = { (points: CGFloat) in size("Ag", points).height }

        try Language.$scoped.withValue(language) {
            let session = boardSession([
                order(1, issuer: .rival(1), good: .tools, quantity: 80, reward: 540, template: .rivalTools)
            ]) { world in
                world.rivals = [RivalTown(
                    id: 1, name: "Mariner's Rest", islandID: 1, culture: .mediterranean, colour: .crimson,
                    age: world.age, treasury: 100, townCenterID: EntityID(raw: 9), ai: RivalAIState()
                )]
            }
            let card = try #require(session.ordersBoard.cards.first)
            let amount = "\(card.quantity) \(GameText.inSentence(card.goodName))"
            var amountHeight = line(fonts.headline)
            if isLarge {
                #expect(size(amount, fonts.headline).width <= column, "the amount takes one line")
            } else {
                // Icon, amount and reward share a line; the favour stands under the reward.
                let taken = 22 + 8 + size(amount, fonts.headline).width + 8 + size(card.reward, fonts.headline).width
                #expect(taken <= column, "the amount takes one line")
                amountHeight = max(22, line(fonts.headline) + 2 + line(fonts.caption2))
            }
            var bottom = 2 + ShortOrderBoard.cardPadding + amountHeight + ShortOrderBoard.cardSpacing
            if !isLarge {
                let header = 10 + 6 + size(card.issuerName, fonts.caption).width + 6 + fonts.caption * 1.6
                    + 6 + size(card.deadline, fonts.caption).width
                #expect(header <= column, "the town, the ferry and the deadline share a line")
                bottom += line(fonts.caption) + ShortOrderBoard.cardSpacing
            }
            // A bordered button adds 7 points above and below its label.
            bottom += max(ShortOrderBoard.buttonHeight, line(fonts.body) + 14)
            #expect(bottom <= list, "armed \(armed), large \(isLarge): \(bottom) of \(list)")
        }
    }
    #expect(ShortOrderBoard.buttonHeight >= 44)
}

@MainActor
@Test("scenario: the short card is shorter, and a closed one keeps its place", arguments: [
    DynamicTypeSize.large, .accessibility1
])
func theShortCardKeepsItsPlaceWhenClosed(typeSize: DynamicTypeSize) {
    func height(_ view: some View) -> CGFloat {
        let sized = view.dynamicTypeSize(typeSize).frame(width: 276).fixedSize(horizontal: false, vertical: true)
        return NSHostingView(rootView: sized).fittingSize.height
    }
    let session = boardSession([order(1)])
    session.toggleOrdersBoard()
    let offer = session.ordersBoard.cards[0]
    let open = height(ShortOrderCardView(card: offer, session: session))
    #expect(open < height(OrderCardView(card: offer, session: session, isTV: false)))
    session.world.orders.orders[0].state = .declined
    #expect(height(ShortOrderCardView(card: session.ordersBoard.cards[0], session: session)) == open)
}
#endif

@MainActor
@Test("scenario: the header counts the offers", arguments: [
    OfferCount(offers: 0), OfferCount(offers: 1, en: "1 offer", de: "1 Angebot"),
    OfferCount(offers: 2, en: "2 offers", de: "2 Angebote")
])
private func theHeaderCountsTheOffers(count: OfferCount) {
    let accepted = order(9, state: .accepted)
    let offers = (0 ..< count.offers).map { order(OrderID($0 + 1)) }
    let board = boardSession([accepted] + offers).ordersBoard
    #expect(board.offerCountText == count.en)
    Language.$scoped.withValue(.de) {
        #expect(board.offerCountText == count.de)
    }
}

@MainActor
@Test("scenario: VoiceOver reads the title the short card leaves out, and that it goes by ship")
func voiceOverReadsTheTitle() throws {
    let card = try #require(boardSession([order(1)]).ordersBoard.cards.first)
    #expect(card.spokenAmount == "Timber for the fleet, 54 planks, $540, +2 favour")
    #expect(GameText.string("orders.byShip.a11y", in: .en) == "By ship")
    #expect(GameText.string("orders.byShip.a11y", in: .de) == "Per Schiff")
}
