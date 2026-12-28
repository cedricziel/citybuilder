// The committed game waits under the title until its map is drawn. Spec: `platform-shells` /
// The title stays until the map is drawn.

extension TitleScreenViewModel {
    var isOpeningGame: Bool {
        committedSession?.isUnderTitle == true
    }

    /// Over a town, whose snow swallows the system's clock. Already while it loads under the
    /// title, so the top inset has settled before the town shows.
    var hidesStatusBar: Bool {
        committedSession != nil
    }

    /// A title button acts: no save restore runs and no game is opening.
    var isReadyForTap: Bool {
        !isPreparingCloudSaves && !isOpeningGame
    }

    /// The map of `session` drew its first frame, or the wait for it ran out.
    func reveal(_ session: GameSession) {
        guard session === committedSession, session.isUnderTitle else { return }
        session.reveal()
    }

    /// The view runs this from when the game mounts, so a map that never draws keeps nobody out.
    func revealAfterTimeout(_ session: GameSession) async {
        guard session.isUnderTitle, await (try? Task.sleep(for: revealTimeout)) != nil else { return }
        // The map's first update keeps the main thread busy, and a wait can run out meanwhile. Its report
        // comes a frame later, so the fallback waits for a pause that nothing stretched. Three tries at
        // most: a main thread that stays busy keeps nobody out either.
        let clock = ContinuousClock()
        for _ in 0 ..< 3 {
            let start = clock.now
            guard await (try? Task.sleep(for: revealGrace)) != nil else { return }
            if clock.now - start < revealGrace + .milliseconds(100) { break }
        }
        reveal(session)
    }
}
