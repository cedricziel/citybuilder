import Foundation
import Testing
@testable import CityCore
@testable import CityUI

// persistence-save-load / Loading a backup is reported (openspec/changes/safe-town-saves).

private let gameID = UUID()

private final class BackupSaveFacade: SaveStoreFacade, @unchecked Sendable {
    let world: World
    let backup: LoadedBackup?

    init(world: World = World.newGame(), backup: LoadedBackup?) {
        self.world = world
        self.backup = backup
    }

    func mostRecentSave() throws -> SaveSummary? {
        SaveSummary(gameID: gameID, writeDate: Date(), displayName: "Town")
    }

    func load(gameID _: UUID) throws -> World {
        world
    }

    func loadReportingBackup(gameID _: UUID) throws -> LoadedTown {
        LoadedTown(world: world, backup: backup)
    }
}

@MainActor
private func opened(_ facade: BackupSaveFacade) throws -> GameSession {
    let title = TitleScreenViewModel(saveStore: facade, sessionFactory: { GameSession(world: $0) })
    title.continueRequested()
    return try #require(title.committedSession)
}

private func worldInDebt() -> World {
    var world = World.newGame()
    world.economy.balance = -10
    return world
}

private var title: String {
    "Loaded an earlier save"
}

@MainActor
@Test("scenario: the player is told about the backup")
func backupHoldsTheGameUntilResume() throws {
    let session = try opened(BackupSaveFacade(backup: LoadedBackup(writtenAt: Date())))
    #expect(session.banner?.title == title)
    #expect(session.heldCard == session.banner)

    session.step()
    #expect(session.world.tickCount == 0)

    session.dismissHeldCard()
    session.step()
    #expect(session.world.tickCount == 1)
    #expect(session.banner?.title != title)
}

@MainActor
@Test("scenario: a normal load shows no banner")
func goodSaveShowsNoCard() throws {
    let session = try opened(BackupSaveFacade(backup: nil))
    #expect(session.banner == nil)
    #expect(session.heldCard == nil)
}

@MainActor
@Test("scenario: a backup of a town in debt shows two cards in turn")
func backupCardComesBeforeTheDeficitHint() throws {
    let session = try opened(BackupSaveFacade(world: worldInDebt(), backup: LoadedBackup(writtenAt: nil)))
    #expect(session.banner?.title == title)

    session.dismissHeldCard()
    #expect(session.banner?.title.hasPrefix("In the red") == true)
    session.step()
    #expect(session.world.tickCount == 0)

    session.dismissHeldCard()
    session.step()
    #expect(session.world.tickCount == 1)
}

@MainActor
@Test("Resume leaves a paused game paused", arguments: ["button", "pause control", "Esc"])
func resumeDoesNotUnpause(way: String) throws {
    let session = try opened(BackupSaveFacade(backup: LoadedBackup(writtenAt: nil)))
    session.isPaused = true

    switch way {
    case "button": session.dismissHeldCard()
    case "pause control": session.togglePause()
    default:
        var state = StepBackState()
        CityRootView.stepBack(session: session, state: &state)
    }

    #expect(session.heldCard == nil)
    #expect(session.isPaused)
}

// MARK: - Wording

private var berlin: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
    return calendar
}

private func date(_ day: Int, _ hour: Int, _ minute: Int) -> Date {
    berlin.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
}

private func text(savedAt: Date?, in language: Language = .en, clock: Locale.HourCycle = .zeroToTwentyThree) -> String {
    GameSession.backupCard(writtenAt: savedAt, now: date(24, 16, 0), calendar: berlin, in: language, hourCycle: clock).description
}

private let damaged = "The latest save of this town was damaged. You are playing from the save before it"

@Test("the card says when the backup was made: today, yesterday or the date")
func cardNamesTheTime() {
    #expect(text(savedAt: date(24, 14, 32)) == "\(damaged), made today at 14:32.")
    #expect(text(savedAt: date(23, 14, 32)) == "\(damaged), made yesterday at 14:32.")
    #expect(text(savedAt: date(20, 14, 32)) == "\(damaged), made on Dec 20, 2026.")
}

@Test("the card follows the player's clock")
func cardFollowsTheClock() {
    let twelveHour = text(savedAt: date(24, 14, 32), clock: .oneToTwelve)
    #expect(twelveHour.contains("2:32"))
    #expect(twelveHour.contains("PM"))
}

@Test("the card speaks German")
func cardInGerman() {
    let start = "Der letzte Spielstand von dieser Stadt war beschädigt. Du spielst mit dem davor"
    #expect(text(savedAt: date(24, 14, 32), in: .de) == "\(start), gespeichert heute um 14:32.")
    #expect(text(savedAt: date(23, 9, 5), in: .de) == "\(start), gespeichert gestern um 09:05.")
    #expect(text(savedAt: date(20, 14, 32), in: .de) == "\(start), gespeichert am 20. Dez. 2026.")
}

@Test("without a date the card says no time")
func cardWithoutADate() {
    #expect(text(savedAt: nil) == "\(damaged).")
}
