import Testing
@testable import CityCore
@testable import CityUI

// What a player sees while the game is held or lost (#774).

@MainActor
@Test("Ships & islands says the game is stopped while a card holds it")
func theShipsSheetSaysTheGameIsStopped() {
    let town = PortTown()
    let session = town.session
    #expect(session.heldNotice == nil)

    session.showDeficitHint()
    #expect(session.heldNotice == "The game is stopped. Your changes take effect when you resume.")
    #expect(Language.$scoped.withValue(.de) { session.heldNotice }
        == "Das Spiel steht. Deine Änderungen gelten, sobald es weitergeht.")

    session.dismissHeldCard()
    #expect(session.heldNotice == nil)
}

@MainActor
@Test("a lost town shows no sailing note")
func aLostTownShowsNoSailingNote() {
    func town(isLost: Bool) -> PortTown {
        let town = PortTown.islandGame()
        town.session.world.economy.gameOver = isLost
        town.session.noteSailingEvents(in: [.shipStillIdle(ship: EntityID(raw: 9000))])
        town.session.presentSailingNote(in: town.session.snapshot)
        return town
    }

    #expect(town(isLost: false).session.shownNote?.title == "Your ship is still at anchor")
    #expect(town(isLost: true).session.shownNote == nil)
}
