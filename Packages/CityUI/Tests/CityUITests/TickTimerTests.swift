import CityCore
import Foundation
import Testing
@testable import CityUI

// Scenarios from openspec/specs/platform-shells/spec.md, Requirement: A closed
// game stops ticking. The tests fire the timer by hand, so none waits for it.

private final class NoSaves: SaveStoreFacade, @unchecked Sendable {
    func mostRecentSave() throws -> SaveSummary? {
        nil
    }

    func load(gameID _: UUID) throws -> World {
        World.newGame()
    }
}

@MainActor
@Test("scenario: A closed game's timer no longer fires")
func scenarioAClosedGamesTimerNoLongerFires() throws {
    let session = GameSession(world: World.newGame())
    let timer = try #require(session.tickTimer)
    timer.fire()
    #expect(session.world.tickCount > 0, "a firing ticks a running game at once")

    session.end()
    let ticksAtClose = session.world.tickCount
    timer.fire()

    #expect(!timer.isValid)
    #expect(session.world.tickCount == ticksAtClose)
}

@MainActor
@Test("scenario: A replaced game is released and its timer stops")
func scenarioAReplacedGameIsReleased() throws {
    let viewModel = TitleScreenViewModel(saveStore: NoSaves(), sessionFactory: { GameSession(world: $0) })
    viewModel.commit(world: World.newGame())
    weak var first = viewModel.committedSession
    let firstTimer = try #require(first?.tickTimer)

    viewModel.commit(world: World.newGame())
    weak var second = viewModel.committedSession
    let secondTimer = try #require(second?.tickTimer)

    #expect(first == nil)
    #expect(!firstTimer.isValid)
    #expect(secondTimer.isValid, "the new town runs")

    viewModel.returnToTitle()

    #expect(second == nil)
    #expect(!secondTimer.isValid)
}

@MainActor
@Test("scenario: A game dropped without closing stops its timer")
func scenarioAGameDroppedWithoutClosing() throws {
    var session: GameSession? = GameSession(world: World.newGame())
    let timer = try #require(session?.tickTimer)
    weak var released = session

    session = nil
    #expect(released == nil, "the timer holds the game weakly")
    timer.fire()

    #expect(!timer.isValid)
}
