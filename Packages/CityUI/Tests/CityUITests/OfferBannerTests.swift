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

/// The banner of an offer that lapses when `season` begins, on an upright phone, where Orders is a
/// line in More, or on a screen with an Orders button.
@MainActor
private func offerBanner(
    from issuer: OrderIssuer, lapsingAt season: UInt64, inMenu: Bool
) throws -> SessionBanner {
    let template: OrderTemplate = issuer == .crown ? .crownTimber : .rivalTools
    let session = boardSession([
        order(
            1, issuer: issuer, good: template == .crownTimber ? .planks : .tools, template: template,
            offerEnds: season * CalendarState.ticksPerSeason
        )
    ]) { world in
        world.rivals = [RivalTown(
            id: 1, name: "Mosshold", islandID: 1, culture: .mediterranean, colour: .crimson,
            age: world.age, treasury: 100, townCenterID: EntityID(raw: 9), ai: RivalAIState()
        )]
    }
    let screen = inMenu ? CGSize(width: 375, height: 667) : CGSize(width: 667, height: 375)
    session.adopt(HUDLayout.make(size: screen, idiom: .phone))
    session.noteBannerEvents(in: [.orderOffered(order: 1, issuer: issuer)])
    return try #require(session.banner)
}

@MainActor
@Test("scenario: an offer's banner says before which season to accept it", arguments: seasons.indices, [true, false])
func theBannerNamesTheSeasonTheOfferEndsAt(index: Int, inMenu: Bool) throws {
    let season = seasons[index]
    let place = inMenu ? " in the menu" : ""
    let crown = try offerBanner(from: .crown, lapsingAt: season.season, inMenu: inMenu)
    #expect(crown.description ==
        "Timber for the fleet, by Spring 1203. Pays $540 and 2 favour. Accept it under \"Orders\"\(place) before \(season.en).")
    let rival = try offerBanner(from: .rival(1), lapsingAt: season.season, inMenu: inMenu)
    #expect(rival.description == "Tools for a neighbour, by Spring 1203. Your own ship has to bring it. " +
        "Pays $540 and 2 favour. Accept it under \"Orders\"\(place) before \(season.en).")

    try Language.$scoped.withValue(.de) {
        let ort = inMenu ? " im Menü" : ""
        let crown = try offerBanner(from: .crown, lapsingAt: season.season, inMenu: inMenu)
        #expect(crown.description == "Bretter für die Flotte, bis Frühling 1203. Lohn: $540 und 2 Gunst. " +
            "Vor dem \(season.de) unter „Aufträge“\(ort) annehmen.")
        let rival = try offerBanner(from: .rival(1), lapsingAt: season.season, inMenu: inMenu)
        #expect(rival.description == "Werkzeug für die Nachbarn, bis Frühling 1203. Dein eigenes Schiff muss die Ware " +
            "bringen. Lohn: $540 und 2 Gunst. Vor dem \(season.de) unter „Aufträge“\(ort) annehmen.")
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
        let banner = try offerBanner(from: .rival(1), lapsingAt: 12, inMenu: true)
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
