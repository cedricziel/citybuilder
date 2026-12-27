// The committed game waits under the title until its map is drawn. Spec: `platform-shells` /
// The title stays until the map is drawn.

extension TitleScreenViewModel {
    var isOpeningGame: Bool {
        committedSession?.isUnderTitle == true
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
        reveal(session)
    }
}
