import CityCore
import CityPersistence
import CityUI
import Foundation
import os
import SwiftUI
#if os(iOS)
import UIKit
#endif

/// The app shells' one way to their saved games: it gives the title screen its
/// saves, attaches autosave to each game and passes on the app's lifecycle. The
/// save rules live in `AutosaveCoordinator` and `SaveStore`. Spec:
/// `persistence-save-load` / Autosave.
@MainActor
public final class AutosaveHub {
    private static let logger = Logger(subsystem: "com.cedricziel.citybuilder", category: "AutosaveHub")

    private let store: SaveStore
    private let isEnabled: Bool
    private let stopsTownInBackground: Bool
    private let clock: any AutosaveClock
    private let didSave: @MainActor (UUID) -> Void
    private let didAutosave: @MainActor (UUID) -> Void
    private let didDelete: @MainActor (UUID) -> Void
    private var coordinator: AutosaveCoordinator?
    /// Held until the game ends, so closing the Mac's window can't free it before the last save.
    private var session: GameSession?
    /// The game on screen, autosaved or not: sync may have to move it.
    private weak var inPlay: GameSession?
    /// The town whose last autosave went to `didAutosave`, which may hold it back.
    private var heldTown: UUID?
    /// While true, a write is the player leaving.
    private var isLeaving = false

    /// `isEnabled` is false for UI-test and screenshot launches, whose seeded
    /// worlds are not saved unasked. Apple TV uploads saves to iCloud:
    /// `didAutosave` runs after an autosave made during play, which may wait,
    /// and `didSave` after every rename and every other save, and when the
    /// player leaves a town whose autosave may still be waiting. `didDelete`
    /// runs after a town is deleted.
    public init(
        store: SaveStore, isEnabled: Bool = true,
        terminationNotification: Notification.Name? = AutosaveHub.terminationNotification,
        clock: any AutosaveClock = SystemAutosaveClock(),
        stopsTownInBackground: Bool = AutosaveHub.stopsTownInBackgroundByDefault,
        didSave: @escaping @MainActor (UUID) -> Void = { _ in },
        didAutosave: @escaping @MainActor (UUID) -> Void = { _ in },
        didDelete: @escaping @MainActor (UUID) -> Void = { _ in }
    ) {
        // Before adoption, which would miss a legacy save left as a temporary file.
        store.recoverInterruptedSaves()
        // Not on Apple TV: iCloud holds a record with the legacy ID and would restore it.
        #if !os(tvOS)
        store.adoptLegacySave()
        #endif
        self.store = store
        self.isEnabled = isEnabled
        self.stopsTownInBackground = stopsTownInBackground
        self.clock = clock
        self.didSave = didSave
        self.didAutosave = didAutosave
        self.didDelete = didDelete
        guard let terminationNotification else { return }
        // Posted on the main thread; handled before the post returns.
        NotificationCenter.default.addObserver(forName: terminationNotification, object: nil, queue: nil) { [weak self] _ in
            MainActor.assumeIsolated { self?.appLeftForeground() }
        }
    }

    /// iOS can end an app swiped away in the switcher without it reaching
    /// `.background`. The Mac's delegate handles its own termination.
    public nonisolated static var terminationNotification: Notification.Name? {
        #if os(iOS)
        UIApplication.willTerminateNotification
        #else
        nil
        #endif
    }

    /// The Mac's town runs on behind other windows; elsewhere it is not left
    /// to the system to suspend the app.
    public nonisolated static var stopsTownInBackgroundByDefault: Bool {
        #if os(macOS)
        false
        #else
        true
        #endif
    }

    /// The saves, for the title screen.
    public var titleStore: any SaveStoreFacade {
        TitleSaveStore(store: store, hub: self)
    }

    /// The bundled test town, for the title screen's settings.
    public var testTown: TestTownSource {
        TestTownSource(
            isOffered: { await TestTown.isOffered() },
            load: { [store] in try TestTown.load(decodingWith: store) }
        )
    }

    /// `make` plus autosave. `make` sets the session's own `onEnd`.
    public func sessionFactory(_ make: @escaping GameSessionFactory) -> GameSessionFactory {
        { world in
            let session = make(world)
            self.attach(to: session)
            return session
        }
    }

    /// The pause menu, saving through the hub. A quit without saving stops autosave before `onQuit`.
    public func pauseMenu(
        _ platform: PauseMenuPlatform, for session: GameSession, onQuit: (@MainActor () -> Void)? = nil
    ) -> PauseMenuConfig {
        PauseMenuConfig(
            platform: platform,
            onSaveGame: { try self.save(session) },
            onQuit: onQuit.map { quit in
                {
                    self.stopForQuit()
                    quit()
                }
            }
        )
    }

    private func attach(to session: GameSession) {
        endAutosave()
        coordinator = nil
        inPlay = session
        let ownEnd = session.onEnd
        session.onEnd = { [weak self] in
            ownEnd?()
            self?.inPlay = nil
        }
        guard isEnabled else { return }
        self.session = session
        let coordinator = AutosaveCoordinator(
            store: store,
            clock: clock,
            gameProvider: { [weak session] in
                guard let session, !session.isScratch else { return nil }
                return (session.gameID, session.world)
            },
            onResult: { [weak self, weak session, store] result in
                switch result {
                case let .saved(date):
                    session?.lastAutosave = date
                    session?.noteSaveSucceeded()
                    if let session { self?.autosaved(session.gameID) }
                case .failed:
                    if let session { session.noteAutosaveFailed(townIsSaved: store.exists(gameID: session.gameID)) }
                }
            }
        )
        session.onPlayStep = { [weak coordinator] in coordinator?.playStepped() }
        session.onSeasonChange = { [weak coordinator] in coordinator?.request(.seasonChange) }
        let previousEnd = session.onEnd
        session.onEnd = { [weak self, weak session] in
            previousEnd?()
            // A game replaced by a newer one has been ended already.
            if let session, self?.session === session { self?.endAutosave() }
        }
        self.coordinator = coordinator
    }

    /// The player saves by hand. A scratch game has nothing to save.
    public func save(_ session: GameSession) throws {
        guard !session.isScratch else { return }
        do {
            if let coordinator {
                try coordinator.save(session.world, gameID: session.gameID)
            } else {
                try store.save(session.world, gameID: session.gameID)
            }
        } catch {
            Self.logger.error("save failed: \(error)")
            throw SaveFailure(townIsSaved: store.exists(gameID: session.gameID), underlying: error)
        }
        session.noteSaveSucceeded()
        report(session.gameID)
    }

    func noteRenamed(_ gameID: UUID) {
        report(gameID)
    }

    func noteDeleted(_ gameID: UUID) {
        didDelete(gameID)
    }

    /// Moves the game on screen off `gameID`, which another device changed,
    /// onto a copy of its save, and returns the copy's ID. Nil when that town
    /// isn't being played. `seen` runs once the player was told.
    public func moveTownInPlay(from gameID: UUID, seen: @escaping @MainActor (TownKeptTwice) -> Void) -> UUID? {
        guard let inPlay, inPlay.gameID == gameID, !inPlay.isScratch,
              let copy = try? store.keepCopy(of: gameID)
        else { return nil }
        // A snapshot still being written must not replace what sync downloads.
        store.retire(gameID: gameID)
        inPlay.townMoved(TownKeptTwice(original: gameID, copy: copy), in: titleStore, seen: seen)
        return copy
    }

    /// Resolves once no autosave is running or waiting. For tests.
    func waitUntilIdle() async {
        await coordinator?.waitUntilIdle()
    }

    /// Ends the game the hub still holds, which saves it.
    func endGame() {
        session?.end()
    }

    /// Saves and stops the town on `.background` only: a pulled-down shade already
    /// turns the app inactive. Read in the `App`, the phase covers every window.
    public func scenePhaseChanged(_ phase: ScenePhase) {
        inPlay?.isOutOfSight = stopsTownInBackground && phase == .background
        if phase == .background { appLeftForeground() }
    }

    /// The app went to the background or is about to terminate.
    public func appLeftForeground() {
        guard let coordinator, let session else { return }
        leave(session, coordinator) { coordinator.request(.leavingForeground) }
    }

    /// The player chose to quit without saving: no write at termination.
    public func stopForQuit() {
        coordinator?.stop()
    }

    /// Writes the game's last state and lets the session go.
    private func endAutosave() {
        guard let coordinator, let session else { return }
        leave(session, coordinator) { coordinator.end() }
        self.session = nil
    }

    /// The player leaves the game, or the app the foreground: written at once,
    /// and an autosave that may be held back is reported so that it goes out
    /// now, even when there was nothing new to write.
    private func leave(_ session: GameSession, _ coordinator: AutosaveCoordinator, write: () -> Void) {
        // A running write's result would come too late to count as leaving.
        if coordinator.finishRunningWrite() { heldTown = session.gameID }
        isLeaving = true
        write()
        isLeaving = false
        if heldTown == session.gameID { report(session.gameID) }
    }

    private func autosaved(_ gameID: UUID) {
        guard !isLeaving else { return report(gameID) }
        heldTown = gameID
        didAutosave(gameID)
    }

    private func report(_ gameID: UUID) {
        if heldTown == gameID { heldTown = nil }
        didSave(gameID)
    }

    public static var isEnabledForLaunch: Bool {
        #if DEBUG
        !UITestSeed.disablesAutosave(fromArguments: ProcessInfo.processInfo.arguments)
        #else
        true
        #endif
    }
}
