import CityCore
import CityPersistence
import CityShell
import Foundation
import Testing
@testable import CityUI

/// The app as a shell builds it, on a real save folder.
@MainActor
private struct App {
    let store: SaveStore
    let hub: AutosaveHub

    init(_ directory: URL, didSave: @escaping @MainActor (UUID) -> Void = { _ in }) {
        store = SaveStore(baseDirectory: directory)
        hub = AutosaveHub(store: store, didSave: didSave)
    }

    /// A window's title screen, on screen.
    func title() -> TitleScreenViewModel {
        let title = TitleScreenViewModel(
            saveStore: hub.titleStore,
            sessionFactory: hub.sessionFactory { GameSession(world: $0) }
        )
        title.titleAppeared()
        return title
    }

    func savedTick(_ gameID: UUID) throws -> UInt64 {
        try UInt64(store.load(gameID: gameID).tickCount)
    }

    func bytes(_ gameID: UUID) throws -> Data {
        try Data(contentsOf: store.url(for: gameID))
    }
}

@MainActor
private func newGame(_ title: TitleScreenViewModel, seed: UInt64) throws -> GameSession {
    title.commit(world: World.newGame(layout: .singleIsland, seed: seed), isNewGame: true)
    return try #require(title.committedSession)
}

@MainActor
private func play(_ session: GameSession, ticks: Int) {
    for _ in 0 ..< ticks {
        session.step()
    }
}

@MainActor
@Suite("App shell saves")
struct AutosaveHubTests {
    private let directory = FileManager.default.temporaryDirectory.appendingPathComponent("shell-\(UUID().uuidString)")

    @Test("two towns, backgrounded in turn, each keep their own save and Continue opens the last one")
    func townsKeepTheirSaves() throws {
        let app = App(directory)
        let title = app.title()
        let townA = try newGame(title, seed: 0)
        play(townA, ticks: 30)
        app.hub.appLeftForeground()
        title.returnToTitle()
        title.titleAppeared()
        #expect(try app.savedTick(townA.gameID) == 30)
        let bytesA = try app.bytes(townA.gameID)

        let townB = try newGame(title, seed: 1)
        play(townB, ticks: 10)
        app.hub.appLeftForeground()
        #expect(townB.gameID != townA.gameID)
        #expect(try app.savedTick(townB.gameID) == 10)

        let relaunched = App(directory)
        let next = relaunched.title()
        next.continueRequested()
        let continued = try #require(next.committedSession)
        #expect(continued.gameID == townB.gameID)
        play(continued, ticks: 5)
        relaunched.hub.appLeftForeground()
        #expect(try relaunched.savedTick(townB.gameID) == 15)
        #expect(try relaunched.bytes(townA.gameID) == bytesA)
    }

    @Test("the app moves the last release's save to an ID of its own")
    func legacySaveAdopted() throws {
        let earlier = SaveStore(baseDirectory: directory)
        try earlier.save(World.newGame(layout: .singleIsland, seed: 0), gameID: SaveStore.legacyGameID)

        let title = App(directory).title()

        #expect(!FileManager.default.fileExists(atPath: earlier.url(for: SaveStore.legacyGameID).path))
        let adopted = try #require(title.mostRecentSave)
        #expect(adopted.gameID != SaveStore.legacyGameID)
    }

    @Test("the app restores a save an interrupted write left behind, then adopts it")
    func interruptedSaveRecovered() throws {
        let earlier = SaveStore(baseDirectory: directory)
        try earlier.save(World.newGame(layout: .singleIsland, seed: 0), gameID: SaveStore.legacyGameID)
        let legacy = earlier.url(for: SaveStore.legacyGameID)
        try FileManager.default.moveItem(at: legacy, to: legacy.appendingPathExtension("tmp"))

        let title = App(directory).title()

        let restored = try #require(title.mostRecentSave)
        #expect(restored.gameID != SaveStore.legacyGameID)
        #expect(!FileManager.default.fileExists(atPath: legacy.appendingPathExtension("tmp").path))
    }

    @Test("Quit to Title on the win sheet saves the town once and ends the game")
    func winSheetQuit() throws {
        var saves = 0
        let app = App(directory) { _ in saves += 1 }
        let title = app.title()
        let town = try newGame(title, seed: 0)
        play(town, ticks: 3)
        let menu = TitleScreenHost.injectQuitToTitle(into: app.hub.pauseMenu(.iOS, for: town), viewModel: title)

        let quit = try #require(ScenarioWonView.quitToTitle(from: town, pauseMenu: menu))
        quit()

        #expect(title.committedSession == nil)
        #expect(town.onEnd == nil)
        #expect(saves == 1)
        #expect(try app.savedTick(town.gameID) == 3)
        // A second write would have kept the first as the backup.
        let backup = app.store.url(for: town.gameID).appendingPathExtension("bak")
        #expect(!FileManager.default.fileExists(atPath: backup.path))
    }

    @Test("Save Game writes the town's own save, and Quit Without Saving writes nothing after it")
    func pauseMenu() throws {
        let app = App(directory)
        let town = try newGame(app.title(), seed: 0)
        play(town, ticks: 3)
        var quit = false
        let menu = app.hub.pauseMenu(.mac, for: town) { quit = true }

        try menu.onSaveGame()
        #expect(try app.savedTick(town.gameID) == 3)

        play(town, ticks: 3)
        menu.onQuit?()
        app.hub.appLeftForeground()
        #expect(quit)
        #expect(try app.savedTick(town.gameID) == 3)
    }

    @Test("a game left behind by a closed window is saved before Continue reads it")
    func reopenedWindow() throws {
        let app = App(directory)
        let first = app.title()
        let left = try newGame(first, seed: 0)
        play(left, ticks: 1)
        try app.hub.pauseMenu(.mac, for: left).onSaveGame()
        play(left, ticks: 499)

        // The window closed: its views are gone and nothing ended the game.
        let reopened = app.title()
        reopened.continueRequested()

        let continued = try #require(reopened.committedSession)
        #expect(continued.world.tickCount == 500)
        play(continued, ticks: 1)
        app.hub.appLeftForeground()
        #expect(try app.savedTick(left.gameID) == 501)
    }
}
