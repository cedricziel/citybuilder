import CityCore
import CityRender2D
import Foundation
import SwiftUI
import Testing
@testable import CityUI

// Spec: `platform-shells` / The title stays until the map is drawn.

private final class OneTownFacade: SaveStoreFacade, @unchecked Sendable {
    var isBroken = false
    private let summary = SaveSummary(gameID: UUID(), writeDate: Date(), displayName: "Town")

    func mostRecentSave() throws -> SaveSummary? {
        summary
    }

    func load(gameID _: UUID) throws -> World {
        if isBroken { throw NSError(domain: "broken", code: 0) }
        return World.newGame(layout: .singleIsland, seed: 0)
    }
}

@MainActor
private final class Title {
    let store = OneTownFacade()
    private(set) var viewModel: TitleScreenViewModel!
    private(set) var games: [GameSession] = []
    private(set) var reveals = 0

    init() {
        // Weak: a mounted host's tasks can outlast the test.
        viewModel = TitleScreenViewModel(saveStore: store, sessionFactory: { [weak self] world in
            let session = GameSession(world: world)
            session.onReveal = { [weak self] in self?.reveals += 1 }
            self?.games.append(session)
            return session
        })
        viewModel.holdsGameUnderTitle = true
        viewModel.titleAppeared()
    }

    func continueGame() throws -> GameSession {
        viewModel.continueRequested()
        return try #require(viewModel.committedSession)
    }
}

@MainActor
@Test("scenario: the title stays until the map is drawn, and leaves once")
func titleStaysUntilTheMapIsDrawn() throws {
    let title = Title()
    let session = try title.continueGame()
    #expect(session.isUnderTitle)
    #expect(title.viewModel.isOpeningGame)
    #expect(title.reveals == 0)

    title.viewModel.reveal(session)
    title.viewModel.reveal(session)
    #expect(!session.isUnderTitle)
    #expect(!title.viewModel.isOpeningGame)
    #expect(title.reveals == 1)
}

@MainActor
@Test("scenario: the status bar hides as a town starts opening and returns on the title")
func theStatusBarHidesAsATownStartsOpening() throws {
    let title = Title()
    #expect(!title.viewModel.hidesStatusBar)

    let session = try title.continueGame()
    #expect(title.viewModel.isOpeningGame)
    #expect(title.viewModel.hidesStatusBar, "the inset settles before the town shows")

    title.viewModel.reveal(session)
    #expect(title.viewModel.hidesStatusBar)

    title.viewModel.returnToTitle()
    #expect(!title.viewModel.hidesStatusBar)
}

@MainActor
@Test("scenario: a town that fails to open leaves the status bar")
func aTownThatFailsToOpenLeavesTheStatusBar() {
    let title = Title()
    title.store.isBroken = true
    title.viewModel.continueRequested()
    #expect(title.viewModel.committedSession == nil)
    #expect(!title.viewModel.hidesStatusBar)
}

@MainActor
@Test("scenario: the game does not tick before it is revealed")
func noTicksBeforeTheReveal() throws {
    let title = Title()
    let session = try title.continueGame()
    let tick = session.world.tickCount
    for _ in 0 ..< 3 {
        session.timerFired()
    }
    #expect(session.world.tickCount == tick)

    title.viewModel.reveal(session)
    session.timerFired()
    #expect(session.world.tickCount > tick)
}

@MainActor
@Test("scenario: a second tap while the game opens does nothing")
func secondTapDoesNothing() throws {
    let title = Title()
    let session = try title.continueGame()

    title.viewModel.continueRequested()
    title.viewModel.newGameRequested()
    title.viewModel.campaignsRequested()
    title.viewModel.savedTownsRequested()
    title.viewModel.settingsRequested()
    title.viewModel.commit(world: World.newGame())

    #expect(title.games.count == 1)
    #expect(title.viewModel.committedSession === session)
    #expect(!title.viewModel.presentingNewGameDialog)
    #expect(title.viewModel.chapterSelect == nil)
    #expect(title.viewModel.savedTowns == nil)
    #expect(!title.viewModel.presentingSettings)
}

@MainActor
@Test("scenario: a town that fails to load leaves the title up with its error")
func failedLoadStaysOnTheTitle() {
    let title = Title()
    title.store.isBroken = true
    title.viewModel.continueRequested()
    #expect(title.viewModel.loadFailure != nil)
    #expect(title.viewModel.committedSession == nil)
    #expect(!title.viewModel.isOpeningGame)
}

@MainActor
@Test("scenario: leaving to the title and continuing waits for the map again")
func continuingAgainWaitsAgain() throws {
    let title = Title()
    try title.viewModel.reveal(title.continueGame())
    title.viewModel.returnToTitle()

    let again = try title.continueGame()
    #expect(again.isUnderTitle)
    title.viewModel.reveal(again)
    #expect(title.reveals == 2)
}

@MainActor
@Test("scenario: a game started from inside a game is seen at once")
func restartInsideAGameIsNotCovered() throws {
    let title = Title()
    try title.viewModel.reveal(title.continueGame())

    title.viewModel.commit(world: World.newGame())
    let restarted = try #require(title.viewModel.committedSession)
    #expect(!restarted.isUnderTitle)
    #expect(title.reveals == 2)
}

@MainActor
@Test("scenario: a banner raised while the game opens waits for the reveal")
func bannerWaitsForTheReveal() throws {
    let title = Title()
    let session = try title.continueGame()
    let banner = SessionBanner(title: "Fire!", description: "A house burns.")
    session.show(banner)
    #expect(session.banner == nil)

    title.viewModel.reveal(session)
    #expect(session.banner == banner)
}

@MainActor
@Test("scenario: the host's title covers a new game")
func hostCoversANewGame() {
    let viewModel = TitleScreenHost.makeViewModel(
        saveStore: OneTownFacade(), sessionFactory: { GameSession(world: $0) }, pauseMenuFactory: { _ in nil },
        cloudSync: nil, campaignProgress: CampaignProgressModel()
    )
    viewModel.commit(world: World.newGame())
    #expect(viewModel.committedSession?.isUnderTitle == true)
}

/// Keeps the main thread, as the map's first update does.
private func keepBusy(seconds: Double) {
    Thread.sleep(forTimeInterval: seconds)
}

@MainActor
@Test("scenario: a wait that runs out while the main thread is busy lets the map report first", arguments: [10, 100])
func busyMainThreadDoesNotLetTheFallbackWin(millisecondsIn: Int) async throws {
    let title = Title()
    title.viewModel.revealTimeout = .milliseconds(50)
    title.viewModel.revealGrace = .seconds(1)
    let session = try title.continueGame()
    let fallback = Task { await title.viewModel.revealAfterTimeout(session) }
    // Busy from before the wait runs out, or from after it has.
    try await Task.sleep(for: .milliseconds(millisecondsIn))
    keepBusy(seconds: 1.2)
    // A frame later the map reports.
    try await Task.sleep(for: .milliseconds(20))
    #expect(session.isUnderTitle)

    await fallback.value
    #expect(!session.isUnderTitle)
}

#if os(macOS)
/// Stands in for the map: it hands the test what the real one would call.
private struct MapStub: View {
    @Environment(\.onMapDrawn) private var onMapDrawn
    @State private var id = UUID()
    let mounted: (UUID, @escaping @MainActor () -> Void) -> Void

    var body: some View {
        Color.clear.onAppear {
            if let onMapDrawn { mounted(id, onMapDrawn) }
        }
    }
}

@MainActor
private func wait(seconds: Double = 0.2, until done: @MainActor () -> Bool = { false }) async throws {
    let end = Date(timeIntervalSinceNow: seconds)
    while !done(), Date() < end {
        try await Task.sleep(for: .milliseconds(10))
    }
}

/// Runs `body` with the title screen in a window and every map a `MapStub`.
@MainActor
private func withHostedTitle(
    _ viewModel: TitleScreenViewModel,
    body: @MainActor (_ maps: @MainActor () -> [UUID], _ drawMap: @MainActor () -> Void) async throws -> Void
) async throws {
    let registry = SnapshotRendererRegistry.shared
    let previous = registry.factory
    defer { registry.factory = previous }
    var maps: [UUID] = []
    var report: (@MainActor () -> Void)?
    registry.factory = { _, _, _, _, _, _, _, _, _, _, _, _, _ in
        AnyView(MapStub { id, onMapDrawn in
            maps.append(id)
            report = onMapDrawn
        })
    }
    let window = testWindow(contentRect: CGRect(x: 0, y: 0, width: 800, height: 600), styleMask: [.titled])
    window.contentView = NSHostingView(rootView: TitleScreenHost(viewModel: viewModel))
    defer { window.contentView = nil }
    try await wait()
    try await body({ maps }, { report?() })
}

@MainActor
@Test("scenario: a map that never draws is revealed after the wait")
func mapThatNeverDrawsIsRevealed() async throws {
    let title = Title()
    title.viewModel.revealTimeout = .milliseconds(100)
    let session = try title.continueGame()
    await title.viewModel.revealAfterTimeout(session)
    #expect(!session.isUnderTitle)
    #expect(title.reveals == 1)
}

/// Stands in for the title's picture and notes what becomes of it.
private struct PictureStub: View {
    @Environment(\.isMapPaused) private var isPaused
    let note: (String) -> Void

    var body: some View {
        Color.clear
            .onAppear { note("shown") }
            .onDisappear { note("gone") }
            .onChange(of: isPaused, initial: true) { _, paused in note(paused ? "paused" : "running") }
    }
}

/// These swap the one renderer registry, so they run one at a time.
@MainActor
@Suite(.serialized, .closesWindows)
struct HostedTitleRevealTests {
    @Test("scenario: the map's first frame reveals the game without rebuilding it")
    func firstDrawnFrameReveals() async throws {
        let title = Title()
        title.viewModel.revealTimeout = .seconds(60)
        try await withHostedTitle(title.viewModel) { maps, drawMap in
            let session = try title.continueGame()
            try await wait(seconds: 5) { !maps().isEmpty }
            #expect(maps().count == 1)
            #expect(session.isUnderTitle)

            drawMap()
            try await wait()
            #expect(!session.isUnderTitle)
            #expect(maps().count == 1)
        }
    }

    @Test("scenario: the town's picture stays, at rest, while a sheet covers the title")
    func pictureStaysUnderASheet() async throws {
        let registry = SnapshotRendererRegistry.shared
        let previous = registry.factory
        defer { registry.factory = previous }
        var notes: [String] = []
        registry.factory = { _, _, _, _, _, _, _, _, _, _, _, _, _ in AnyView(PictureStub { notes.append($0) }) }
        let title = Title()
        let window = testWindow(contentRect: CGRect(x: 0, y: 0, width: 800, height: 600), styleMask: [.titled])
        window.contentView = NSHostingView(rootView: TitleScreenHost(viewModel: title.viewModel))
        defer { window.contentView = nil }
        // The town is built off the main thread first.
        try await wait(seconds: 60) { notes.contains("shown") }
        #expect(notes.filter { $0 != "shown" } == ["running"])

        notes = []
        title.viewModel.presentingNewGameDialog = true
        try await wait(seconds: 5) { !notes.isEmpty }
        try await wait()
        #expect(notes == ["paused"])

        notes = []
        title.viewModel.presentingNewGameDialog = false
        try await wait(seconds: 5) { !notes.isEmpty }
        try await wait()
        #expect(notes == ["running"])

        // A game opening under the title leaves the picture up.
        notes = []
        _ = try title.continueGame()
        try await wait(seconds: 5) { !notes.isEmpty }
        try await wait()
        #expect(!notes.contains("gone"))
    }

    @Test("scenario: the wait counts from when the map is mounted")
    func mountingStartsTheWait() async throws {
        let title = Title()
        title.viewModel.revealTimeout = .milliseconds(100)
        try await withHostedTitle(title.viewModel) { _, _ in
            let session = try title.continueGame()
            try await wait(seconds: 5) { !session.isUnderTitle }
            #expect(!session.isUnderTitle)
        }
    }
}

@MainActor
@Test("scenario: the covered game takes no keys", .closesWindows)
func coveredGameTakesNoKeys() throws {
    let title = Title()
    let session = try title.continueGame()
    let window = testWindow(contentRect: CGRect(x: 0, y: 0, width: 200, height: 200), styleMask: [.titled])
    let view = MacMapInputHost.MonitorView()
    view.session = session
    window.contentView?.addSubview(view)
    defer { view.stopMonitoring() }
    let key = String(BuildCategory.town.hotkey)
    let event = try #require(NSEvent.keyEvent(
        with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber,
        context: nil, characters: key, charactersIgnoringModifiers: key, isARepeat: false, keyCode: 0
    ))

    #expect(view.handle(event) === event)
    #expect(session.buildRail.openDrawer == nil)

    title.viewModel.reveal(session)
    #expect(view.handle(event) == nil)
}
#endif
