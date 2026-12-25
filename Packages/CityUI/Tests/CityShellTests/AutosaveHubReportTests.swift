import CityPersistence
import Foundation
import Testing
@testable import CityCore
@testable import CityShell
@testable import CityUI

/// A shell that uploads: what the hub tells it about each save.
@MainActor
private final class Shell {
    private(set) var saved: [UUID] = []
    private(set) var autosaved: [UUID] = []
    /// Whether the town's save was on disk each time `didSave` ran.
    private(set) var onDiskWhenSaved: [Bool] = []
    let clock = SteppingClock()
    let store: SaveStore
    private(set) var hub: AutosaveHub!

    init() {
        store = SaveStore(baseDirectory: FileManager.default.temporaryDirectory
            .appendingPathComponent("shell-\(UUID().uuidString)"))
        hub = AutosaveHub(
            store: store, terminationNotification: nil, clock: clock,
            didSave: { [unowned self] in
                saved.append($0)
                onDiskWhenSaved.append(store.exists(gameID: $0))
            },
            didAutosave: { [unowned self] in autosaved.append($0) }
        )
    }

    func newGame() throws -> (TitleScreenViewModel, GameSession) {
        let title = TitleScreenViewModel(
            saveStore: hub.titleStore,
            sessionFactory: hub.sessionFactory { GameSession(world: $0) }
        )
        title.titleAppeared()
        title.commit(world: World.newGame(layout: .singleIsland, seed: 0), isNewGame: true)
        return try (title, #require(title.committedSession))
    }

    /// Plays past the autosave interval, so the town is written once.
    func playToAutosave(_ town: GameSession) async {
        startAutosave(town)
        await hub.waitUntilIdle()
    }

    /// The write is still running, or its result not yet in, when this returns.
    func startAutosave(_ town: GameSession) {
        clock.advance(AutosaveCoordinator.defaultInterval)
        town.step()
    }
}

private final class SteppingClock: AutosaveClock, @unchecked Sendable {
    private let lock = NSLock()
    private var date = Date(timeIntervalSince1970: 1_000_000)

    func now() -> Date {
        lock.withLock { date }
    }

    func advance(_ seconds: TimeInterval) {
        lock.withLock { date += seconds }
    }
}

@MainActor
@Suite("App shell reports saves")
struct AutosaveHubReportTests {
    @Test("a periodic autosave is reported as one the shell may hold back")
    func periodic() async throws {
        let shell = Shell()
        let (_, town) = try shell.newGame()

        await shell.playToAutosave(town)

        #expect(shell.autosaved == [town.gameID])
        #expect(shell.saved.isEmpty)
    }

    @Test("leaving the foreground reports the save it writes, once")
    func leavingWithNewPlay() async throws {
        let shell = Shell()
        let (_, town) = try shell.newGame()
        await shell.playToAutosave(town)
        town.step()

        shell.hub.appLeftForeground()

        #expect(shell.saved == [town.gameID])
        #expect(shell.autosaved == [town.gameID])
    }

    @Test("leaving the foreground reports an autosaved town that has nothing new to write")
    func leavingUnchanged() async throws {
        let shell = Shell()
        let (_, town) = try shell.newGame()
        await shell.playToAutosave(town)

        shell.hub.appLeftForeground()
        shell.hub.appLeftForeground()

        #expect(shell.saved == [town.gameID])
    }

    @Test("leaving the game reports an autosaved town that has nothing new to write")
    func leavingTheGame() async throws {
        let shell = Shell()
        let (title, town) = try shell.newGame()
        await shell.playToAutosave(town)

        title.returnToTitle()

        #expect(shell.saved == [town.gameID])
    }

    @Test("quitting without saving still reports the autosave on disk")
    func quitWithoutSaving() async throws {
        let shell = Shell()
        let (title, town) = try shell.newGame()
        await shell.playToAutosave(town)
        let written = try Data(contentsOf: shell.store.url(for: town.gameID))
        town.step()

        shell.hub.stopForQuit()
        title.returnToTitle()

        #expect(shell.saved == [town.gameID])
        #expect(try Data(contentsOf: shell.store.url(for: town.gameID)) == written)
    }

    @Test("an autosave still being written when the app leaves is reported then, not only held")
    func leavingDuringAWrite() async throws {
        let shell = Shell()
        let (_, town) = try shell.newGame()
        shell.startAutosave(town)
        // Lost meanwhile, so leaving has nothing of its own to write.
        town.world.economy.gameOver = true

        shell.hub.appLeftForeground()

        #expect(shell.saved == [town.gameID])
        #expect(shell.onDiskWhenSaved == [true])
        await shell.hub.waitUntilIdle()
        #expect(shell.saved == [town.gameID])
    }

    @Test("an autosave still being written when the player quits without saving is reported")
    func quitDuringAWrite() throws {
        let shell = Shell()
        let (title, town) = try shell.newGame()
        shell.startAutosave(town)

        shell.hub.stopForQuit()
        title.returnToTitle()

        #expect(shell.saved == [town.gameID])
        #expect(shell.onDiskWhenSaved == [true])
    }

    @Test("a town never autosaved and never written is not reported")
    func nothingToReport() throws {
        let shell = Shell()
        let (title, _) = try shell.newGame()

        shell.hub.appLeftForeground()
        title.returnToTitle()

        #expect(shell.saved.isEmpty)
        #expect(shell.autosaved.isEmpty)
    }
}
