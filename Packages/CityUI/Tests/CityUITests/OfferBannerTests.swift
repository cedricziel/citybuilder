#if canImport(AppKit)
import AppKit
#endif
import CoreGraphics
import Testing
@testable import CityCore
@testable import CityUI

// The banner of an offer says where to accept it and before which season it
// lapses. Spec: `platform-shells` / Order notifications.

private struct Upcoming {
    /// Seasons since the start of 1200; the offer lapses when this one begins.
    let season: UInt64
    let en: String
    let de: String
}

private let seasons = [
    Upcoming(season: 9, en: "summer", de: "Sommer"),
    Upcoming(season: 10, en: "autumn", de: "Herbst"),
    Upcoming(season: 11, en: "winter", de: "Winter"),
    Upcoming(season: 12, en: "spring", de: "Frühling")
]

/// On an upright iPhone Orders is a line in More; the other screens have an Orders button.
private enum Screen {
    case uprightPhone, sidewaysPhone, pad

    var layout: HUDLayout {
        switch self {
        case .uprightPhone: HUDLayout.make(size: CGSize(width: 375, height: 667), idiom: .phone)
        case .sidewaysPhone: HUDLayout.make(size: CGSize(width: 667, height: 375), idiom: .phone)
        case .pad: HUDLayout.make(size: CGSize(width: 834, height: 1210), idiom: .pad)
        }
    }
}

private func offer(from issuer: OrderIssuer, lapsingAt season: UInt64) -> Order {
    let isCrown = issuer == .crown
    return order(
        1, issuer: issuer, good: isCrown ? .planks : .tools, template: isCrown ? .crownTimber : .rivalTools,
        offerEnds: season * CalendarState.ticksPerSeason
    )
}

/// An offer of 50 food that lapses when spring begins.
private let winterFoodOffer = order(
    1, issuer: .rival(1), good: .food, quantity: 50, template: .rivalRations,
    offerEnds: 12 * CalendarState.ticksPerSeason
)

@MainActor
private func offerBanner(_ offer: Order, on screen: Screen) throws -> SessionBanner {
    let session = boardSession([offer]) { world in
        world.rivals = [RivalTown(
            id: 1, name: "Tidemoor", islandID: 1, culture: .mediterranean, colour: .crimson,
            age: world.age, treasury: 100, townCenterID: EntityID(raw: 9), ai: RivalAIState()
        )]
    }
    session.adopt(screen.layout)
    session.noteBannerEvents(in: [.orderOffered(order: offer.id, issuer: offer.issuer)])
    return try #require(session.banner)
}

@MainActor
@Test("scenario: an offer's banner says before which season to accept it", arguments: seasons.indices, [true, false])
func theBannerNamesTheSeasonTheOfferEndsAt(index: Int, inMenu: Bool) throws {
    let season = seasons[index]
    let place = inMenu ? " in the menu" : ""
    let screen: Screen = inMenu ? .uprightPhone : .sidewaysPhone
    let crown = try offerBanner(offer(from: .crown, lapsingAt: season.season), on: screen)
    #expect(crown.description ==
        "Timber for the fleet, by Spring 1203. Pays $540 and 2 favour towards cheaper research. " +
        "Accept it under \"Orders\"\(place) before \(season.en).")
    let rival = try offerBanner(offer(from: .rival(1), lapsingAt: season.season), on: screen)
    #expect(rival.description == "Tools for a neighbour, by Spring 1203. Your own ship has to bring it. " +
        "Pays $540 and 2 favour towards better prices. Accept it under \"Orders\"\(place) before \(season.en).")

    try Language.$scoped.withValue(.de) {
        let ort = inMenu ? " im Menü" : ""
        let crown = try offerBanner(offer(from: .crown, lapsingAt: season.season), on: screen)
        #expect(crown.description == "Bretter für die Flotte, bis Frühling 1203. Lohn: $540 und 2 Gunst für günstigere Forschung. " +
            "Vor dem \(season.de) unter „Aufträge“\(ort) annehmen.")
        let rival = try offerBanner(offer(from: .rival(1), lapsingAt: season.season), on: screen)
        #expect(rival.description == "Werkzeug für die Nachbarn, bis Frühling 1203. Dein eigenes Schiff muss die Ware " +
            "bringen. Lohn: $540 und 2 Gunst für bessere Preise. Vor dem \(season.de) unter „Aufträge“\(ort) annehmen.")
    }
}

@MainActor
@Test("scenario: the banner of a neighbour's offer")
func theBannerOfANeighboursOffer() throws {
    let text = try offerBanner(winterFoodOffer, on: .uprightPhone).description
    #expect(text.contains("Your own ship has to bring it."))
    #expect(text.contains("Accept it under \"Orders\" in the menu before spring."))
}

@MainActor
@Test("scenario: a screen with an Orders button")
func aScreenWithAnOrdersButton() throws {
    let text = try offerBanner(winterFoodOffer, on: .pad).description
    #expect(text.contains("Accept it under \"Orders\" before spring."))
}

@MainActor
@Test("scenario: the banner of the crown's offer")
func theBannerOfTheCrownsOffer() throws {
    try Language.$scoped.withValue(.de) {
        let banner = try offerBanner(offer(from: .crown, lapsingAt: 12), on: .uprightPhone)
        #expect(banner.description.hasSuffix("Vor dem Frühling unter „Aufträge“ im Menü annehmen."))
    }
}

#if canImport(AppKit)
/// The banner's text has no line limit, so it is cut off only where it outgrows its room. This
/// measures it with an iPhone's fonts at the largest size the banner takes (accessibility 1:
/// headline 28 pt, caption 22 pt), which a Mac can't set.
@MainActor
@Test("scenario: the longest offer banner fits a small phone at the largest text", arguments: [320.0, 375.0])
func theLongestOfferBannerFitsASmallPhone(width: Double) throws {
    try Language.$scoped.withValue(.de) {
        let banner = try offerBanner(offer(from: .rival(1), lapsingAt: 12), on: .uprightPhone)
        // 24 points outside the card on each side and 14 inside it.
        let column = width - 2 * 24 - 2 * 14
        func height(_ text: String, _ font: NSFont) -> Double {
            (text as NSString).boundingRect(
                with: NSSize(width: column, height: .greatestFiniteMagnitude),
                options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: [.font: font]
            ).height
        }
        let card = height(banner.title, .systemFont(ofSize: 28, weight: .semibold))
            + height(banner.description, .systemFont(ofSize: 22)) + 18
        // An upright iPhone SE: 667 points, less the top row and the thumb bar.
        #expect(card <= 667 - 160)
    }
}
#endif
