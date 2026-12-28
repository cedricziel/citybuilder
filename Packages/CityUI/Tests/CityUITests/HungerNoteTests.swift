import Testing
@testable import CityCore
@testable import CityUI

// Spec: `platform-shells` / Hunger is told once a shortage.

/// A town with a citizen house that has run out of food.
@MainActor
private struct HungryTown {
    let town = PortTown(homePort: false, colonyPort: false, ship: false)
    let house: EntityID

    var session: GameSession {
        town.session
    }

    init() {
        town.session.world.calendar = CalendarState(startYear: 1200, isActive: true)
        house = town.addCitizens()
        town.session.world.populations[house]?.recordConsumption(of: .food, short: true)
    }

    /// A resident leaves the house, and the note is written.
    func leave() {
        session.noteSailingEvents(in: [.residentLeftHungry(house: house)])
        session.presentSailingNote(in: session.snapshot)
    }
}

@MainActor
struct HungerNoteTests {
    @Test("scenario: people who leave hungry are told, and the note leads to the house")
    func toldAndShown() throws {
        let town = HungryTown()
        town.leave()
        let note = try #require(town.session.shownNote)
        #expect(note.title == "People are leaving hungry")
        #expect(note.text == "A house has run out of food, so people move away. Bread doesn't replace food. Build more farms, or buy food.")
        #expect(note.action == "Show me")

        town.session.acceptNote(animated: false)
        #expect(town.session.selectedTile == town.session.world.buildings[town.house]?.anchor)
        #expect(town.session.shownNote == nil)
    }

    @Test("the note in German")
    func german() {
        let town = HungryTown()
        Language.$scoped.withValue(.de) { town.leave() }
        #expect(town.session.shownNote?.title == "Hunger treibt Leute fort")
    }

    @Test("scenario: one note for a shortage, and a new one after a season without")
    func oncePerShortage() {
        let town = HungryTown()
        town.leave()
        town.session.dismissNote()
        town.session.world.tickCount += CalendarState.ticksPerSeason - 1
        town.leave()
        #expect(town.session.shownNote?.kind != .hunger(town.house))

        town.session.world.tickCount += CalendarState.ticksPerSeason
        town.leave()
        #expect(town.session.shownNote?.kind == .hunger(town.house))
    }

    @Test("a note for a house fed again does not show, and leaves the shortage untold")
    func fedBeforeItShowed() {
        let town = HungryTown()
        town.session.world.populations[town.house]?.recordConsumption(of: .food, short: false)
        town.leave()
        #expect(town.session.shownNote == nil)

        town.session.world.populations[town.house]?.recordConsumption(of: .food, short: true)
        town.leave()
        #expect(town.session.shownNote?.kind == .hunger(town.house))
    }
}
