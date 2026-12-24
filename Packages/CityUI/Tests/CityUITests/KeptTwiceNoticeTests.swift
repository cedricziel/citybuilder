import CityCore
import Foundation
import Testing
#if canImport(AppKit)
import AppKit
#endif
@testable import CityUI

// Task 7.3 of openspec/changes/safe-town-saves: the banner for towns sync
// kept twice (design D10, canvas option A).

private final class TwiceFacade: SaveStoreFacade, @unchecked Sendable {
    var details: [UUID: TownDetails] = [:]

    func add(_ name: String) -> UUID {
        let id = UUID()
        details[id] = TownDetails(defaultName: name, age: .medieval, year: 1206, residents: 96)
        return id
    }

    func mostRecentSave() throws -> SaveSummary? {
        details.keys.first.map { SaveSummary(gameID: $0, writeDate: Date(), displayName: "date") }
    }

    func listSaves() throws -> [SaveSummary] {
        details.keys.map { SaveSummary(gameID: $0, writeDate: Date(), displayName: "date") }
    }

    func load(gameID _: UUID) throws -> World {
        World.newGame()
    }

    func storedDetails(gameID: UUID) -> TownDetails? {
        details[gameID]
    }
}

private let shown = Date(timeIntervalSince1970: 1_700_000_000)

@MainActor
private func title(_ facade: TwiceFacade, kept: [TownKeptTwice]) async -> TitleScreenViewModel {
    let model = TitleScreenViewModel(
        saveStore: facade, sessionFactory: { GameSession(world: $0) },
        cloudSync: TitleScreenCloudSync(restoreSaves: { kept }, isAccountAvailable: { true })
    )
    await model.prepareCloudSaves()
    return model
}

@MainActor
@Test("one town kept twice is named in the banner")
func oneTownKeptTwice() async throws {
    let facade = TwiceFacade()
    let kept = TownKeptTwice(original: facade.add("Saltmere"), copy: facade.add("Saltmere 2"))

    let model = await title(facade, kept: [kept])

    let notice = try #require(model.keptNotice)
    #expect(notice.title == "Both towns are kept")
    #expect(notice.description == "Saltmere was played on two Apple TVs. The one from this Apple TV is now “Saltmere 2”.")
}

@MainActor
@Test("several towns in conflict get one banner")
func severalTownsGetOneBanner() async throws {
    let facade = TwiceFacade()
    let kept = ["Saltmere", "Greenhold", "Fennelby"].map {
        TownKeptTwice(original: facade.add($0), copy: facade.add("\($0) 2"))
    }

    let model = await title(facade, kept: kept)

    let notice = try #require(model.keptNotice)
    #expect(notice.title == "3 towns are kept twice")
    #expect(notice.description == "They were played on two Apple TVs. Those from this Apple TV carry a number in Your Towns.")
}

@MainActor
@Test("a press under way doesn't close the banner unread")
func aPressUnderWayDoesNotCloseTheBanner() async {
    let facade = TwiceFacade()
    let model = await title(facade, kept: [TownKeptTwice(original: facade.add("A"), copy: facade.add("A 2"))])

    // Not on screen yet, then on screen for a moment only.
    model.dismissKeptNotice(at: shown)
    model.keptNoticeAppeared(at: shown)
    model.dismissKeptNotice(at: shown.addingTimeInterval(0.3))
    #expect(model.keptNotice != nil)

    model.dismissKeptNotice(at: shown.addingTimeInterval(1))
    #expect(model.keptNotice == nil)
}

@MainActor
@Test("a banner left unread is still there after a game")
func anUnreadBannerStaysThroughAGame() async {
    let facade = TwiceFacade()
    let model = await title(facade, kept: [TownKeptTwice(original: facade.add("A"), copy: facade.add("A 2"))])

    model.continueRequested()
    model.returnToTitle()

    #expect(model.keptNotice != nil)
}

@MainActor
@Test("no town kept twice shows no banner")
func nothingKeptShowsNoBanner() async {
    let model = await title(TwiceFacade(), kept: [])

    #expect(model.keptNotice == nil)
}

#if canImport(AppKit)
/// The banner's text on Apple TV: the screen less its safe area and the
/// banner's margins and padding.
private let textWidth: CGFloat = 1920 - 2 * 80 - 2 * 24 - 2 * 40

private func lines(_ text: String, font: NSFont) -> Int {
    let size = CGSize(width: textWidth, height: .greatestFiniteMagnitude)
    let height = (text as NSString).boundingRect(
        with: size, options: .usesLineFragmentOrigin, attributes: [.font: font]
    ).height
    return Int((height / NSLayoutManager().defaultLineHeight(for: font)).rounded())
}

/// tvOS draws `.title3` at 48 points and `.body` at 29.
@Test func theGermanBannerFitsTheLongestTownNames() {
    let longest = String(repeating: "W", count: TownName.limit)
    for title in [
        GameText.string("title.keptTwice.title", in: .de),
        GameText.string("title.keptTwice.manyTitle", 99, in: .de)
    ] {
        #expect(lines(title, font: .systemFont(ofSize: 48, weight: .bold)) == 1)
    }
    for message in [
        GameText.string("title.keptTwice.message", longest, longest, in: .de),
        GameText.string("title.keptTwice.manyMessage", in: .de)
    ] {
        #expect(lines(message, font: .systemFont(ofSize: 29)) <= 2)
    }
}
#endif
