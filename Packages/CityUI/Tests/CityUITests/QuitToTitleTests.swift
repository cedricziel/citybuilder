import CityCore
import Foundation
import Testing
@testable import CityUI

// Tests for the Quit-to-Title auto-save flow added by
// `add-game-pause-menu` → M6. Scenarios under `Requirement: Quit to
// Title auto-saves` in
// openspec/changes/add-game-pause-menu/specs/pause-menu/spec.md.

@MainActor
@Test("scenario: quit to title auto-saves silently")
func scenarioQuitToTitleAutoSavesSilently() {
    var saveCount = 0
    var titleTransitions = 0
    let viewModel = PauseMenuViewModel(
        session: GameSession(),
        platform: .mac,
        onSaveGame: { saveCount += 1 },
        onSettings: {},
        onQuitToTitle: { titleTransitions += 1 },
        onQuit: {}
    )
    viewModel.invoke(.quitToTitle)
    #expect(saveCount == 1, "Quit to Title must auto-save first")
    #expect(titleTransitions == 1, "Quit to Title must then transition")
    // Silent — no status row is shown for the auto-save.
    #expect(viewModel.statusMessage == nil)
}

@MainActor
private func viewModelThatCannotSave(
    session: GameSession = GameSession(), onQuitToTitle: @escaping () -> Void
) -> PauseMenuViewModel {
    PauseMenuViewModel(
        session: session,
        platform: .mac,
        onSaveGame: { throw CocoaError(.fileWriteOutOfSpace) },
        onSettings: {},
        onQuitToTitle: onQuitToTitle,
        onQuit: {}
    )
}

@MainActor
@Test("scenario: staying after a failed save")
func failedSaveAsksBeforeLeaving() {
    var titleTransitions = 0
    let viewModel = viewModelThatCannotSave { titleTransitions += 1 }

    viewModel.invoke(.quitToTitle)

    #expect(titleTransitions == 0)
    #expect(viewModel.isConfirmingUnsavedQuit)

    // Stay is the dialog's cancel button, which only closes it.
    viewModel.isConfirmingUnsavedQuit = false
    #expect(titleTransitions == 0)
}

@MainActor
@Test("scenario: quitting anyway")
func quitAnywayLeaves() {
    var titleTransitions = 0
    let viewModel = viewModelThatCannotSave { titleTransitions += 1 }
    viewModel.invoke(.quitToTitle)

    viewModel.quitUnsaved()

    #expect(titleTransitions == 1)
    #expect(!viewModel.isConfirmingUnsavedQuit)
}

@MainActor
@Test("scenario: most-recent save reflects the post-quit world state")
func scenarioMostRecentSaveReflectsThePostQuitWorldState() {
    // Documentary: the auto-save runs against the session's current
    // World immediately before the title transition, so whatever the
    // player did up to that frame is captured. The check is observable
    // here as "onSaveGame is called once with the current world" —
    // assert the call ordering matches.
    var snapshotsBeforeTransition = 0
    var transitionsAfterSave = 0
    var sawSaveFirst = false
    let viewModel = PauseMenuViewModel(
        session: GameSession(),
        platform: .mac,
        onSaveGame: {
            snapshotsBeforeTransition += 1
            if transitionsAfterSave == 0 { sawSaveFirst = true }
        },
        onSettings: {},
        onQuitToTitle: { transitionsAfterSave += 1 },
        onQuit: {}
    )
    viewModel.invoke(.quitToTitle)
    #expect(snapshotsBeforeTransition == 1)
    #expect(transitionsAfterSave == 1)
    #expect(sawSaveFirst, "save must precede the title transition")
}
