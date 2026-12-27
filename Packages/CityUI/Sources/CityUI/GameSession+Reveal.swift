// A game opens under the title, which leaves once the map has drawn. Until then the game doesn't
// tick, take input or make a sound. Spec: `platform-shells` / The title stays until the map is drawn.

extension GameSession {
    var isCovered: Bool {
        isUnderSheet || isUnderPanelSheet || isUnderTitle
    }

    /// The player now sees the game. `onReveal`, where the app shells start its sound, runs once.
    func reveal() {
        isUnderTitle = false
        onReveal?()
        onReveal = nil
        holdOrShowBanners()
    }
}
