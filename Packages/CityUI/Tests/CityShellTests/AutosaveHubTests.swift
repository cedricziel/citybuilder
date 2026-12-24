import CityPersistence
import CityShell
import Foundation
import Testing
@testable import CityCore
@testable import CityUI

/// The app as a shell builds it, on a real save folder.
@MainActor
private struct App {
    let store: SaveStore
    let hub: AutosaveHub

    init(
        _ directory: URL, terminationNotification: Notification.Name? = nil,
        didSave: @escaping @MainActor (UUID) -> Void = { _ in }
    ) {
        store = SaveStore(baseDirectory: directory)
        hub = AutosaveHub(store: store, terminationNotification: terminationNotification, didSave: didSave)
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

private func world(atTick ticks: Int) -> World {
    var world = World.newGame()
    for _ in 0 ..< ticks {
        _ = world.tick()
    }
    return world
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
        let app = App(directory, didSave: { _ in saves += 1 })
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

    @Test("scenario: closing the window")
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

    @Test("Continue on a save that can't be read says so, and nothing writes over that town")
    func unreadableSave() throws {
        let app = App(directory)
        let gameID = UUID()
        try app.store.autosave(world(atTick: 1), gameID: gameID)
        try app.store.autosave(world(atTick: 5), gameID: gameID)
        let target = app.store.url(for: gameID)
        let bytes = try app.bytes(gameID)
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: target.path)

        let title = app.title()
        title.continueRequested()
        app.hub.appLeftForeground()

        #expect(title.loadFailure?.gameID == gameID)
        #expect(title.committedSession == nil)
        try FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: target.path)
        #expect(try app.bytes(gameID) == bytes)
    }

    @Test("Continue on a damaged save opens the backup with its card, and the next save keeps the damaged file")
    func damagedSaveIsReported() throws {
        let app = App(directory)
        let gameID = UUID()
        try app.store.autosave(world(atTick: 1), gameID: gameID)
        try app.store.autosave(world(atTick: 5), gameID: gameID)
        let damage = Data("not json".utf8)
        try damage.write(to: app.store.url(for: gameID))

        let title = app.title()
        title.continueRequested()
        let town = try #require(title.committedSession)
        #expect(town.banner?.title == "Loaded an earlier save")
        app.hub.appLeftForeground()

        #expect(try app.savedTick(gameID) == 1)
        #expect(try Data(contentsOf: app.store.damagedURL(for: gameID)) == damage)
    }

    @Test("the app saves on going to the background, not on turning inactive or active")
    func scenePhases() throws {
        let app = App(directory)
        let town = try newGame(app.title(), seed: 0)
        play(town, ticks: 30)

        app.hub.scenePhaseChanged(.inactive)
        app.hub.scenePhaseChanged(.active)
        #expect(!app.store.exists(gameID: town.gameID))

        app.hub.scenePhaseChanged(.background)
        #expect(try app.savedTick(town.gameID) == 30)
    }

    @Test("an app swiped away saves as it terminates, and not twice on the same tick")
    func termination() throws {
        let name = Notification.Name("terminate-\(UUID().uuidString)")
        let app = App(directory, terminationNotification: name)
        let town = try newGame(app.title(), seed: 0)
        play(town, ticks: 30)
        NotificationCenter.default.post(name: name, object: nil)
        #expect(try app.savedTick(town.gameID) == 30)

        play(town, ticks: 5)
        app.hub.scenePhaseChanged(.background)
        NotificationCenter.default.post(name: name, object: nil)

        #expect(try app.savedTick(town.gameID) == 35)
        // A second write at tick 35 would have made it the backup too.
        let backup = try Data(contentsOf: app.store.backupURL(for: town.gameID))
        #expect(try app.store.decode(backup).tickCount == 30)
    }

    @Test("after a bankruptcy, Quit to Title keeps the town's last live save")
    func quitAfterBankruptcy() throws {
        let app = App(directory)
        let title = app.title()
        let town = try newGame(title, seed: 0)
        play(town, ticks: 30)
        app.hub.appLeftForeground()
        play(town, ticks: 5)
        town.world.economy.gameOver = true
        let menu = PauseMenuViewModel(
            session: town, platform: .iOS,
            onSaveGame: app.hub.pauseMenu(.iOS, for: town).onSaveGame,
            onSettings: {}, onQuitToTitle: { title.returnToTitle() }, onQuit: nil
        )

        menu.invoke(.quitToTitle)

        #expect(title.committedSession == nil)
        #expect(try !app.store.load(gameID: town.gameID).economy.gameOver)
        #expect(try app.savedTick(town.gameID) == 30)
    }

    @Test("after a lost scenario, back to chapters keeps the town's last live save")
    func backToChaptersAfterALoss() throws {
        let app = App(directory)
        let title = app.title()
        let town = try newGame(title, seed: 0)
        title.saveGame = { try app.hub.save($0) }
        play(town, ticks: 30)
        app.hub.appLeftForeground()
        play(town, ticks: 5)
        town.world.scenarioLoss = .deadline

        title.perform(.backToChapters, from: town)

        #expect(title.committedSession == nil)
        #expect(try app.savedTick(town.gameID) == 30)
    }
}

/// Autosaves that fail as on a full disk: the save folder refuses new files.
@MainActor
@Suite("App shell saves on a full disk")
struct FailedAutosaveTests {
    private let directory = FileManager.default.temporaryDirectory.appendingPathComponent("full-\(UUID().uuidString)")

    private func setPermissions(_ permissions: Int) throws {
        try FileManager.default.setAttributes([.posixPermissions: permissions], ofItemAtPath: directory.path)
    }

    private func bannerAfterFailedAutosave(savedBefore: Bool) throws -> SessionBanner? {
        let app = App(directory)
        let town = try newGame(app.title(), seed: 0)
        play(town, ticks: 30)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        if savedBefore {
            try app.hub.save(town)
            play(town, ticks: 1)
        }
        try setPermissions(0o500)
        defer { try? setPermissions(0o755) }
        app.hub.appLeftForeground()
        town.step()
        return town.banner
    }

    @Test("a failed save by hand says whether the town has an earlier save", arguments: [true, false])
    func failedSaveByHand(savedBefore: Bool) throws {
        let app = App(directory)
        let town = try newGame(app.title(), seed: 0)
        play(town, ticks: 30)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        if savedBefore {
            try app.hub.save(town)
        }
        try setPermissions(0o500)
        defer { try? setPermissions(0o755) }

        let failure = #expect(throws: SaveFailure.self) { try app.hub.save(town) }

        #expect(failure?.townIsSaved == savedBefore)
    }

    @Test("after a save that works, the next failed autosave is announced again", arguments: [true, false])
    func announcedAgain(savedByHand: Bool) throws {
        let app = App(directory)
        let town = try newGame(app.title(), seed: 0)
        play(town, ticks: 30)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let title = GameText.string("banner.autosaveFailed.title")
        // Saved already, so both failures say the same thing.
        try app.hub.save(town)
        play(town, ticks: 1)

        func failedAutosaveAnnounces() throws -> Bool {
            try setPermissions(0o500)
            defer { try? setPermissions(0o755) }
            app.hub.appLeftForeground()
            town.step()
            return town.banner?.title == title
        }
        #expect(try failedAutosaveAnnounces())
        play(town, ticks: 200)
        if savedByHand {
            try app.hub.save(town)
        } else {
            app.hub.appLeftForeground()
        }
        play(town, ticks: 1)
        #expect(town.banner?.title != title)
        #expect(try failedAutosaveAnnounces())
    }

    @Test("a failed first autosave doesn't claim a save that isn't there")
    func neverSaved() throws {
        let banner = try #require(try bannerAfterFailedAutosave(savedBefore: false))
        #expect(banner.title == GameText.string("banner.autosaveFailed.title"))
        #expect(banner.description == GameText.string("banner.autosaveFailed.unsavedText"))
    }

    @Test("a failed autosave of a saved town says the last save is safe")
    func saved() throws {
        let banner = try #require(try bannerAfterFailedAutosave(savedBefore: true))
        #expect(banner.description == GameText.string("banner.autosaveFailed.text"))
    }
}
