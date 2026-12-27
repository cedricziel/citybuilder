import CityPersistence
import CityShell
import Foundation
import Testing
@testable import CityCore
@testable import CityUI

// Scenarios from openspec/specs/platform-shells/spec.md, Requirement: A town out
// of sight stands still. The tests fire the timer by hand, so none waits for it.

@MainActor
private struct Shell {
    let store: SaveStore
    let hub: AutosaveHub
    let town: GameSession

    init(stopsTownInBackground: Bool = true, isEnabled: Bool = true) throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("away-\(UUID().uuidString)")
        store = SaveStore(baseDirectory: directory)
        hub = AutosaveHub(
            store: store, isEnabled: isEnabled, terminationNotification: nil,
            stopsTownInBackground: stopsTownInBackground
        )
        let title = TitleScreenViewModel(
            saveStore: hub.titleStore,
            sessionFactory: hub.sessionFactory { GameSession(world: $0) }
        )
        title.titleAppeared()
        title.commit(world: World.newGame(layout: .singleIsland, seed: 0), isNewGame: true)
        town = try #require(title.committedSession)
    }

    /// Fires the tick timer and returns how many ticks the town moved on.
    func fire(times: Int = 1) -> UInt64 {
        let before = town.world.tickCount
        for _ in 0 ..< times {
            town.timerFired()
        }
        return UInt64(town.world.tickCount - before)
    }

    /// The phases iOS walks through on the way out and back.
    func leave() {
        hub.scenePhaseChanged(.inactive)
        hub.scenePhaseChanged(.background)
    }

    func comeBack() {
        hub.scenePhaseChanged(.inactive)
        hub.scenePhaseChanged(.active)
    }
}

@MainActor
@Suite("A town out of sight stands still")
struct BackgroundStopTests {
    @Test("scenario: leaving the app and coming back keeps the player's speed, with no ticks made up")
    func leaveAndReturn() throws {
        let shell = try Shell()
        shell.town.speed = .triple
        let perFiring = UInt64(GameSpeed.triple.rawValue)

        shell.leave()
        #expect(shell.fire(times: 50) == 0)
        #expect(!shell.town.isPaused, "not the player's pause")

        shell.comeBack()
        #expect(shell.fire() == perFiring)
        #expect(shell.town.speed == .triple)
    }

    @Test("scenario: a town the player paused stays paused")
    func playerPause() throws {
        let shell = try Shell()
        shell.town.togglePause()

        shell.leave()
        shell.comeBack()

        #expect(shell.town.isPaused)
        #expect(shell.fire(times: 5) == 0)
    }

    @Test("scenario: a town stopped by a notice stays stopped by it")
    func notice() throws {
        let shell = try Shell()
        shell.town.showDeficitHint()

        shell.leave()
        shell.comeBack()

        #expect(shell.town.deficitHint != nil)
        #expect(shell.fire(times: 5) == 0)
    }

    @Test("scenario: turning inactive does not stop the town")
    func inactive() throws {
        let shell = try Shell()

        shell.hub.scenePhaseChanged(.inactive)

        #expect(shell.fire() == 1)
    }

    @Test("scenario: leaving saves the town as it stood, and nothing changes it while away")
    func saveOnLeaving() throws {
        let shell = try Shell()
        #expect(shell.fire(times: 30) == 30)

        shell.leave()
        _ = shell.fire(times: 30)

        #expect(try shell.store.load(gameID: shell.town.gameID).tickCount == 30)
        #expect(shell.town.world.tickCount == 30)
    }

    @Test("scenario: leaving and coming back again and again")
    func repeated() throws {
        let shell = try Shell()
        for _ in 0 ..< 3 {
            shell.leave()
            shell.leave()
            #expect(shell.fire(times: 3) == 0)
            shell.comeBack()
            shell.comeBack()
            #expect(shell.fire() == 1)
        }
    }

    @Test("scenario: a game that is not autosaved stands still too")
    func withoutAutosave() throws {
        let shell = try Shell(isEnabled: false)

        shell.leave()

        #expect(shell.fire() == 0)
    }

    @Test("scenario: a shell that lets its town run in the background")
    func keepsRunning() throws {
        let shell = try Shell(stopsTownInBackground: false)

        shell.leave()

        #expect(shell.fire() == 1)
    }

    @Test("only the Mac lets its town run in the background by default")
    func platformDefault() {
        #if os(macOS)
        #expect(!AutosaveHub.stopsTownInBackgroundByDefault)
        #else
        #expect(AutosaveHub.stopsTownInBackgroundByDefault)
        #endif
    }
}
