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
    private let didSave: @MainActor (UUID) -> Void
    private let didDelete: @MainActor (UUID) -> Void
    private var coordinator: AutosaveCoordinator?
    /// Held until the game ends, so closing the Mac's window can't free it before the last save.
    private var session: GameSession?
    /// The game on screen, autosaved or not: sync may have to move it.
    private weak var inPlay: GameSession?

    /// `isEnabled` is false on Apple TV, and for UI-test and screenshot
    /// launches, whose seeded worlds are not saved unasked. `didSave` runs
    /// after every save and rename (Apple TV uploads them to iCloud), and
    /// `didDelete` after a town is deleted.
    public init(
        store: SaveStore, isEnabled: Bool = true,
        terminationNotification: Notification.Name? = AutosaveHub.terminationNotification,
        didSave: @escaping @MainActor (UUID) -> Void = { _ in },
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
        self.didSave = didSave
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
        coordinator?.end()
        coordinator = nil
        self.session = nil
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
            gameProvider: { [weak session] in
                guard let session, !session.isScratch else { return nil }
                return (session.gameID, session.world)
            },
            onResult: { [weak session, store, didSave] result in
                switch result {
                case let .saved(date):
                    session?.lastAutosave = date
                    session?.noteSaveSucceeded()
                    if let session { didSave(session.gameID) }
                case .failed:
                    if let session { session.noteAutosaveFailed(townIsSaved: store.exists(gameID: session.gameID)) }
                }
            }
        )
        session.onPlayStep = { [weak coordinator] in coordinator?.playStepped() }
        session.onSeasonChange = { [weak coordinator] in coordinator?.request(.seasonChange) }
        let previousEnd = session.onEnd
        session.onEnd = { [weak self, weak coordinator] in
            previousEnd?()
            coordinator?.end()
            self?.session = nil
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
        didSave(session.gameID)
    }

    func noteRenamed(_ gameID: UUID) {
        didSave(gameID)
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

    /// Ends the game the hub still holds, which saves it.
    func endGame() {
        session?.end()
    }

    /// Saves on `.background` only: a pulled-down shade already turns the app inactive.
    public func scenePhaseChanged(_ phase: ScenePhase) {
        if phase == .background { appLeftForeground() }
    }

    /// The app went to the background or is about to terminate.
    public func appLeftForeground() {
        coordinator?.request(.leavingForeground)
    }

    /// The player chose to quit without saving: no write at termination.
    public func stopForQuit() {
        coordinator?.stop()
    }

    public static var isEnabledForLaunch: Bool {
        #if DEBUG
        !UITestSeed.disablesAutosave(fromArguments: ProcessInfo.processInfo.arguments)
        #else
        true
        #endif
    }
}
