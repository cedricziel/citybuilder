import CityCore
import Foundation
import Testing
@testable import CityUI

// Tests for the PauseMenuViewModel added by `add-game-pause-menu` →
// M2. Scenarios under `Requirement: Modal pause menu over the running
// game` in
// openspec/changes/add-game-pause-menu/specs/pause-menu/spec.md.

@MainActor
@Test("scenario: pause menu surfaces five actions on mac")
func scenarioPauseMenuSurfacesFiveActionsOnMac() {
    let session = GameSession()
    let viewModel = PauseMenuViewModel(
        session: session,
        platform: .mac,
        onSaveGame: {},
        onSettings: {},
        onQuitToTitle: {},
        onQuit: {}
    )
    let kinds = viewModel.actions.map(\.kind)
    #expect(kinds == [.resume, .saveGame, .settings, .quitToTitle, .quit])
}

@MainActor
@Test("scenario: pause menu hides quit on ios")
func scenarioPauseMenuHidesQuitOnIOS() {
    let session = GameSession()
    let viewModel = PauseMenuViewModel(
        session: session,
        platform: .iOS,
        onSaveGame: {},
        onSettings: {},
        onQuitToTitle: {},
        onQuit: nil
    )
    let kinds = viewModel.actions.map(\.kind)
    #expect(kinds == [.resume, .saveGame, .settings, .quitToTitle])
}

@MainActor
@Test("Pause menu on Apple TV offers no Quit even when one is wired")
func pauseMenuOnAppleTVHasNoQuit() {
    let viewModel = PauseMenuViewModel(
        session: GameSession(),
        platform: .tvOS,
        onSaveGame: {},
        onSettings: {},
        onQuitToTitle: {},
        onQuit: {}
    )
    #expect(viewModel.actions.map(\.kind) == [.resume, .saveGame, .settings, .quitToTitle])
}

@MainActor
@Test("scenario: resume toggles ispaused off")
func scenarioResumeTogglesIsPausedOff() {
    let session = GameSession()
    session.isPaused = true
    let viewModel = PauseMenuViewModel(
        session: session, platform: .mac,
        onSaveGame: {}, onSettings: {}, onQuitToTitle: {}, onQuit: {}
    )
    viewModel.invoke(.resume)
    #expect(session.isPaused == false)
}

@MainActor
@Test("scenario: save game invokes savestore")
func scenarioSaveGameInvokesSaveStore() {
    var saveCount = 0
    let viewModel = PauseMenuViewModel(
        session: GameSession(),
        platform: .mac,
        onSaveGame: { saveCount += 1 },
        onSettings: {},
        onQuitToTitle: {},
        onQuit: {}
    )
    viewModel.invoke(.saveGame)
    #expect(saveCount == 1)
}

@MainActor
@Test("scenario: pause menu hides quit-to-title when callback nil")
func scenarioPauseMenuHidesQuitToTitleWhenCallbackNil() {
    // Pre-title-screen: shells pass nil for onQuitToTitle. The row
    // hides until the title-screen change lands.
    let viewModel = PauseMenuViewModel(
        session: GameSession(),
        platform: .mac,
        onSaveGame: {},
        onSettings: {},
        onQuitToTitle: nil,
        onQuit: {}
    )
    #expect(!viewModel.actions.map(\.kind).contains(.quitToTitle))
}

@MainActor
@Test("scenario: save game surfaces success or failure inline")
func scenarioSaveGameSurfacesSuccessOrFailureInline() {
    enum FakeSaveError: Error { case disk }
    var fail = false
    let viewModel = PauseMenuViewModel(
        session: GameSession(),
        platform: .mac,
        onSaveGame: { if fail { throw FakeSaveError.disk } },
        onSettings: {},
        onQuitToTitle: {},
        onQuit: {}
    )
    viewModel.invoke(.saveGame)
    #expect(viewModel.statusMessage == "Saved")
    #expect(viewModel.statusDuration == 2)
    fail = true
    viewModel.invoke(.saveGame)
    let message = viewModel.statusMessage ?? ""
    #expect(message.hasPrefix("Couldn't save"))
}

@MainActor
@Test("a failed save by hand says so plainly, for as long as a banner")
func failedSaveByHandSaysSoPlainly() {
    var townIsSaved = true
    let underlying = CocoaError(.fileWriteNoPermission, userInfo: [NSFilePathErrorKey: "/private/var/town.json"])
    let viewModel = PauseMenuViewModel(
        session: GameSession(), platform: .mac,
        onSaveGame: { throw SaveFailure(townIsSaved: townIsSaved, underlying: underlying) },
        onSettings: {}, onQuitToTitle: {}, onQuit: {}
    )

    viewModel.invoke(.saveGame)
    #expect(viewModel.statusMessage == "Couldn't save. Your last save is safe.")
    #expect(viewModel.statusDuration == TimeInterval(GameSession.bannerTicks) / 10)

    townIsSaved = false
    viewModel.confirmQuit(saving: true)
    #expect(viewModel.statusMessage == "Couldn't save. This town isn't saved yet.")
}

@MainActor
private func quitViewModel(
    events: @escaping (String) -> Void,
    save: @escaping () throws -> Void = {}
) -> PauseMenuViewModel {
    PauseMenuViewModel(
        session: GameSession(), platform: .mac,
        onSaveGame: { try save(); events("save") },
        onSettings: {},
        onQuitToTitle: {},
        onQuit: { events("quit") }
    )
}

@MainActor
@Test("scenario: quit asks before terminating")
func scenarioQuitAsksBeforeTerminating() {
    var events: [String] = []
    let viewModel = quitViewModel { events.append($0) }
    viewModel.invoke(.quit)
    #expect(viewModel.isConfirmingQuit)
    #expect(events.isEmpty)
}

@MainActor
@Test("scenario: save and quit saves then terminates")
func scenarioSaveAndQuitSavesThenTerminates() {
    var events: [String] = []
    let viewModel = quitViewModel { events.append($0) }
    viewModel.invoke(.quit)
    viewModel.confirmQuit(saving: true)
    #expect(events == ["save", "quit"])
}

@MainActor
@Test("scenario: quit without saving skips the save")
func scenarioQuitWithoutSavingSkipsTheSave() {
    var events: [String] = []
    let viewModel = quitViewModel { events.append($0) }
    viewModel.invoke(.quit)
    viewModel.confirmQuit(saving: false)
    #expect(events == ["quit"])
}

@MainActor
@Test("scenario: a failed save keeps the game open")
func scenarioAFailedSaveKeepsTheGameOpen() {
    struct SaveFailed: Error {}
    var events: [String] = []
    let viewModel = quitViewModel(events: { events.append($0) }, save: { throw SaveFailed() })
    viewModel.invoke(.quit)
    viewModel.confirmQuit(saving: true)
    #expect(events.isEmpty)
    #expect(viewModel.statusMessage?.hasPrefix("Couldn't save") == true)
}

@MainActor
@Test("Settings chosen in the pause menu opens over the menu and leaves the game paused")
func settingsFromPauseOpensOverTheMenu() {
    let session = GameSession()
    session.isPaused = true
    var settingsRequested = false
    let viewModel = PauseMenuViewModel(
        session: session,
        platform: .iOS,
        onSaveGame: {},
        onSettings: { settingsRequested = true },
        onQuitToTitle: {},
        onQuit: nil
    )
    viewModel.invoke(.settings)
    #expect(settingsRequested)
    #expect(session.isPaused, "the pause menu stays open under Settings")
    #expect(CityRootView.presentsSettings(fromPauseSheet: true, settingsPresented: true, isPaused: true))
    #expect(!CityRootView.presentsSettings(fromPauseSheet: false, settingsPresented: true, isPaused: true))
    #expect(CityRootView.presentsSettings(fromPauseSheet: false, settingsPresented: true, isPaused: false))
}

@Test("Pause-menu Settings opens the Settings scene when the game has no in-game Settings view")
func pauseSettingsWithoutInGameViewOpensTheSettingsScene() {
    #expect(CityRootView.settingsDestination(hasInGameSettings: false) == .settingsScene)
    #expect(CityRootView.settingsDestination(hasInGameSettings: true) == .sheet)
}
