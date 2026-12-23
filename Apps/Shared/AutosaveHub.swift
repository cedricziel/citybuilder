import CityPersistence
import CityUI
import Foundation

/// Ties the current game's autosave to the app: attaches a coordinator to each
/// session and passes it the app's lifecycle. The rules live in
/// `AutosaveCoordinator` and `SaveStore`. Spec: `persistence-save-load` /
/// Autosave.
@MainActor
final class AutosaveHub {
    private let store: SaveStore
    private let isEnabled: Bool
    private let didSave: @MainActor (UUID) -> Void
    private var coordinator: AutosaveCoordinator?
    /// Held until the game ends, so closing the Mac's window can't free it before the last save.
    private var session: GameSession?

    /// `isEnabled` is false on Apple TV, and for UI-test and screenshot
    /// launches, whose seeded worlds are not saved unasked. `didSave` runs
    /// after every save (Apple TV uploads it to iCloud).
    init(store: SaveStore, isEnabled: Bool = true, didSave: @escaping @MainActor (UUID) -> Void = { _ in }) {
        self.store = store
        self.isEnabled = isEnabled
        self.didSave = didSave
    }

    /// Call once the session's own `onEnd` is set.
    func attach(to session: GameSession) {
        coordinator?.end()
        coordinator = nil
        self.session = nil
        guard isEnabled else { return }
        self.session = session
        let coordinator = AutosaveCoordinator(
            store: store,
            gameProvider: { [weak session] in session.map { ($0.gameID, $0.world) } },
            onResult: { [weak session, didSave] result in
                switch result {
                case let .saved(date):
                    session?.lastAutosave = date
                    if let session { didSave(session.gameID) }
                case .failed:
                    session?.noteAutosaveFailed()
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

    /// The player saves by hand.
    func save(_ session: GameSession) throws {
        if let coordinator {
            try coordinator.save(session.world, gameID: session.gameID)
        } else {
            try store.save(session.world, gameID: session.gameID)
        }
        didSave(session.gameID)
    }

    /// The app went to the background or is about to terminate.
    func appLeftForeground() {
        coordinator?.request(.leavingForeground)
    }

    /// The player chose to quit without saving: no write at termination.
    func stopForQuit() {
        coordinator?.stop()
    }

    static var isEnabledForLaunch: Bool {
        #if DEBUG
        !UITestSeed.disablesAutosave(fromArguments: ProcessInfo.processInfo.arguments)
        #else
        true
        #endif
    }
}
