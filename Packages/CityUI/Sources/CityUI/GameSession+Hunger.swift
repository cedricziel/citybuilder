import CityCore

/// Spec: `platform-shells` / Hunger is told once a shortage.
extension GameSession {
    /// A resident left `house` hungry. The first one of a shortage puts a note ahead of the others.
    func noteHunger(_ house: EntityID) {
        let isNews = notes.lastHungryLeaving.map { world.tickCount >= $0 + CalendarState.ticksPerSeason } ?? true
        notes.lastHungryLeaving = world.tickCount
        guard isNews else { return }
        notes.waiting.removeAll { if case .hunger = $0 { true } else { false } }
        notes.waiting.insert(.hunger(house: house), at: 0)
        notes.shown = nil
    }

    /// Nil once the house is gone or fed. A note that goes unshown leaves the shortage untold, so
    /// the next resident to leave brings it up again.
    func hungerNote(house: EntityID) -> SailingNote? {
        guard let building = world.buildings[house], world.populations[house]?.isShort(.food) == true else {
            notes.lastHungryLeaving = nil
            return nil
        }
        // Winter's shortage still bites in spring, when the farms are at full speed again.
        let blamesWinter = world.blamesWinter(building, seasons: [.winter, .spring])
        return SailingNote(
            kind: .hunger(house),
            title: GameText.string("note.hunger.title"),
            text: GameText.string(blamesWinter ? "note.hunger.text.winter" : "note.hunger.text")
        )
    }
}
