import CityCore

/// The pause button and the tool palette.
public extension GameSession {
    /// The player pauses or resumes: the pause button, the pause hotkeys,
    /// or the Apple TV Menu button. Only these make the toggle sound, not
    /// a pause the game makes itself. Spec: `platform-shells` / Interface
    /// actions make a sound.
    func togglePause() {
        if holdsForCard {
            dismissHeldCard()
        } else {
            isPaused.toggle()
        }
        UISounds.play(.toggle)
    }

    /// The player pauses (the Apple TV Menu button); no-op when paused.
    func pauseByPlayer() {
        guard !isPaused else { return }
        togglePause()
    }

    /// Toggle a tool: tap the same palette button twice to disarm.
    func selectTool(_ tool: BuildTool) {
        guard !isGameOver || tool == .inspect else { return }
        UISounds.play(.select)
        if selectedTool == tool {
            selectedTool = .inspect
        } else {
            selectedTool = tool
            if tool != .inspect {
                selectedTile = nil
            }
        }
    }

    func clearTool() {
        selectedTool = .inspect
    }
}
