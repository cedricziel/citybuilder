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
    /// Towns nothing is stored about. Reading one waits to be released.
    private var unstored: [UUID: TownDetails] = [:]
    let readStarted = DispatchSemaphore(value: 0), readMayEnd = DispatchSemaphore(value: 0)

    func addUnstored(_ name: String) -> UUID {
        let id = UUID()
        unstored[id] = TownDetails(defaultName: name, age: .medieval, year: 1206, residents: 96)
        return id
    }

    /// Returns once a read is waiting.
    func readBegins() async {
        await withCheckedContinuation { continuation in
            DispatchQueue.global().async {
                self.readStarted.wait()
                continuation.resume()
            }
        }
    }

    func readTown(gameID: UUID) -> TownReading {
        guard let town = unstored[gameID] else { return .unreadable(details[gameID]) }
        readStarted.signal()
        readMayEnd.wait()
        return .ready(town)
    }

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

/// The towns the title reported as seen.
private actor Seen {
    private(set) var towns: [TownKeptTwice] = []

    func add(_ more: [TownKeptTwice]) {
        towns += more
    }
}

/// What the next sync reports.
private final class Reports: @unchecked Sendable {
    var towns: [TownKeptTwice]

    init(_ towns: [TownKeptTwice] = []) {
        self.towns = towns
    }
}

@MainActor
private func title(_ facade: TwiceFacade, kept: [TownKeptTwice], seen: Seen = Seen()) async -> TitleScreenViewModel {
    await title(facade, reports: Reports(kept), seen: seen)
}

@MainActor
private func title(_ facade: TwiceFacade, reports: Reports, seen: Seen = Seen()) async -> TitleScreenViewModel {
    let model = TitleScreenViewModel(
        saveStore: facade, sessionFactory: { GameSession(world: $0) },
        cloudSync: TitleScreenCloudSync(
            restoreSaves: { reports.towns }, isAccountAvailable: { true }, keptTownsSeen: { await seen.add($0) }
        )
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
@Test("closing the banner reports the towns as seen")
func closingTheBannerReportsItSeen() async {
    let facade = TwiceFacade()
    let kept = TownKeptTwice(original: facade.add("A"), copy: facade.add("A 2"))
    let seen = Seen()
    let model = await title(facade, kept: [kept], seen: seen)

    model.keptNoticeAppeared(at: shown)
    model.dismissKeptNotice(at: shown.addingTimeInterval(1))
    await model.keptNoticeTask?.value

    #expect(await seen.towns == [kept])
}

// The move during play (task 7.2): the session's banner, and the title's if the
// player didn't see it.

@MainActor
@Test("play goes on in the copy, under a banner that takes its place in turn")
func playGoesOnInTheCopy() {
    let facade = TwiceFacade()
    let town = TownKeptTwice(original: facade.add("Saltmere"), copy: facade.add("Saltmere 2"))
    let session = GameSession(world: World.newGame())
    session.gameID = town.original
    session.show(SessionBanner(title: "Earlier", description: ""))
    var seen: [TownKeptTwice] = []

    session.townMoved(town, in: facade) { seen.append($0) }

    #expect(session.gameID == town.copy)
    #expect(session.banner?.title == "Both towns are kept")
    #expect(session.banner?.description == "Another Apple TV played Saltmere. You go on in “Saltmere 2”.")
    #expect(session.isShowingKeptNotice)

    session.keptNoticeSeen()

    #expect(seen == [town])
    #expect(!session.isShowingKeptNotice)
    #expect(session.banner?.title == "Earlier")
}

@MainActor
@Test("a banner not seen in the game comes back on the title screen", arguments: [false, true])
func anUnseenBannerComesBackOnTheTitle(wasSeen: Bool) async throws {
    let facade = TwiceFacade()
    let town = TownKeptTwice(original: facade.add("Saltmere"), copy: facade.add("Saltmere 2"))
    let model = await title(facade, kept: [])
    model.continueRequested()
    let session = try #require(model.committedSession)
    session.townMoved(town, in: facade) { _ in }
    if wasSeen { session.keptNoticeSeen() }

    model.returnToTitle()
    await model.keptNoticeTask?.value

    #expect((model.keptNotice == nil) == wasSeen)
}

// The title screen is built again after every game, and syncs again: the sync
// still reports a town until it was seen.

@MainActor
@Test("a town quit before its banner was read is counted once", arguments: [false, true])
func aTownQuitEarlyIsCountedOnce(syncsFirst: Bool) async throws {
    let facade = TwiceFacade()
    let town = TownKeptTwice(original: facade.add("Saltmere"), copy: facade.add("Saltmere 2"))
    let reports = Reports()
    let model = await title(facade, reports: reports)
    model.continueRequested()
    try #require(model.committedSession).townMoved(town, in: facade) { _ in }
    reports.towns = [town]

    model.returnToTitle()
    if !syncsFirst { await model.keptNoticeTask?.value }
    await model.prepareCloudSaves()
    await model.keptNoticeTask?.value

    #expect(model.keptNotice?.title == "Both towns are kept")
}

@MainActor
@Test("a title banner left unread is not counted again after a game")
func anUnreadTitleBannerIsNotCountedAgain() async {
    let facade = TwiceFacade()
    let model = await title(facade, kept: [TownKeptTwice(original: facade.add("A"), copy: facade.add("A 2"))])

    model.continueRequested()
    model.returnToTitle()
    await model.prepareCloudSaves()

    #expect(model.keptNotice?.title == "Both towns are kept")
}

@MainActor
@Test("a banner that was read stays away, though the report of that is still under way", arguments: [false, true])
func aReadBannerStaysAway(readInGame: Bool) async throws {
    let facade = TwiceFacade()
    let town = TownKeptTwice(original: facade.add("A"), copy: facade.add("A 2"))
    // The sync has not heard yet that the town was seen.
    let reports = Reports(readInGame ? [] : [town])
    let model = await title(facade, reports: reports)
    if !readInGame {
        model.keptNoticeAppeared(at: shown)
        model.dismissKeptNotice(at: shown.addingTimeInterval(1))
    }
    model.continueRequested()
    if readInGame {
        let session = try #require(model.committedSession)
        session.townMoved(town, in: facade) { _ in }
        session.keptNoticeSeen()
        reports.towns = [town]
    }

    model.returnToTitle()
    await model.prepareCloudSaves()

    #expect(model.keptNotice == nil)
}

@MainActor
@Test("of two calls under way, the one that names fewer towns doesn't win")
func theLaterBannerStands() async {
    let facade = TwiceFacade()
    let slow = TownKeptTwice(original: facade.addUnstored("A"), copy: facade.add("A 2"))
    let quick = TownKeptTwice(original: facade.add("B"), copy: facade.add("B 2"))
    let model = await title(facade, kept: [])

    let first = Task { await model.noteKeptTwice([slow]) }
    await facade.readBegins()
    await model.noteKeptTwice([quick])
    facade.readMayEnd.signal()
    await first.value

    #expect(model.keptNotice?.title == "2 towns are kept twice")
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

@MainActor
@Test("a large banner without a button is padded evenly")
func largeBannerPadding() {
    let during = SessionBannerView(banner: nil, isLarge: true)
    #expect(during.padding.bottom == during.padding.top)
    // The focused button grows, so there is more room under it.
    let title = SessionBannerView(banner: nil, onResume: {}, isLarge: true)
    #expect(title.padding.bottom > title.padding.top)
}
