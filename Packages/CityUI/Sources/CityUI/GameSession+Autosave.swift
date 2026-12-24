import CityCore
import Foundation

public extension GameSession {
    /// Ends the game: stops the tick timer and runs `onEnd` once. The title
    /// screen calls this when it drops the session.
    func end() {
        tickTimer?.invalidate()
        let handler = onEnd
        onEnd = nil
        handler?()
    }

    /// Tells the shell a step ran, and when it crossed into a new season.
    internal func notifyAutosaveHooks(after events: [WorldEvent]) {
        if events.contains(where: { if case .seasonChanged = $0 { true } else { false } }) {
            onSeasonChange?()
        }
        onPlayStep?()
    }

    /// Failed autosaves in a row are announced once, and again after this long.
    private static let failureReminder: TimeInterval = 180

    /// The autosave went wrong: say so through the session banner. The
    /// previous save, when the town has one, is untouched.
    func noteAutosaveFailed(townIsSaved: Bool, now: Date = Date()) {
        // A clock set back counts as due.
        if let announced = autosaveFailureAnnounced,
           (0 ..< Self.failureReminder).contains(now.timeIntervalSince(announced)) { return }
        autosaveFailureAnnounced = now
        show(SessionBanner(
            title: GameText.string("banner.autosaveFailed.title"),
            description: GameText.string(townIsSaved ? "banner.autosaveFailed.text" : "banner.autosaveFailed.unsavedText")
        ))
    }

    /// A save worked: the next failure is news again, and one still waiting
    /// to show is no longer true.
    func noteSaveSucceeded() {
        autosaveFailureAnnounced = nil
        bannerQueue.removeAll { $0.banner.title == GameText.string("banner.autosaveFailed.title") }
    }

    /// "Autosaved 2 minutes ago", or nil before the first autosave.
    internal func autosaveLine(now: Date = Date()) -> String? {
        guard let lastAutosave else { return nil }
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = Language.current.locale
        formatter.dateTimeStyle = .named
        formatter.unitsStyle = .full
        let elapsed = max(now.timeIntervalSince(lastAutosave), 0)
        let ago = elapsed < 60
            ? formatter.localizedString(fromTimeInterval: 0)
            : formatter.localizedString(for: lastAutosave, relativeTo: now)
        return GameText.string("pause.autosaved", ago)
    }
}

extension World {
    /// Bankrupt or a lost scenario: saving now would replace the town's last live state.
    var isLost: Bool {
        isBankrupt || scenarioLoss != nil
    }
}
