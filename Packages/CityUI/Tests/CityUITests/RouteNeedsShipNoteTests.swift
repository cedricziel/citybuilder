import Foundation
import Testing
@testable import CityCore
@testable import CityUI

// The note after Commit. Spec: `platform-shells` / A planned route without a
// ship says so.

private let idleShip = Ship(
    id: EntityID(raw: 7000), position: Fixed2D(x: Fixed(10), y: Fixed(10)), heading: .zero,
    routeID: nil, waypointIdx: 0, cargo: [:], state: .idle, shipClass: .default
)

private extension RouteFixture {
    /// Plans and commits a route between the two ports, runs a tick and gives its ID.
    @MainActor
    func commitRoute() throws -> EntityID {
        session.beginRouteAuthoring(from: playerPort)
        session.handleTap(at: TileCoordinate(x: 12, y: 4))
        try #require(authoring).setManifest([.loadUpTo(good: .planks, qty: 20)], forPort: playerPort)
        session.commitRouteAuthoring()
        session.step()
        return try #require(session.world.routes.keys.max { $0.raw < $1.raw })
    }
}

@MainActor
@Test("scenario: a committed route says it needs a ship, and leads to the one that is free")
func aCommittedRouteSaysItNeedsAShip() throws {
    let fixture = try RouteFixture(ships: [idleShip])
    let route = try fixture.commitRoute()
    let note = try #require(fixture.session.shownNote)
    #expect(note.kind == .routeNeedsShip(route))
    #expect(note.title == "Route needs a ship")
    #expect(note.text == "It carries nothing until a ship sails it.")
    #expect(note.action == "Ships & islands")

    fixture.session.acceptNote(animated: false)
    #expect(fixture.session.isRoutesPresented)
    #expect(fixture.session.routeToReveal == route)
    #expect(fixture.session.shownNote == nil)
}

@MainActor
@Test("scenario: with no free ship the note says to build one")
func withoutAFreeShipTheNoteSaysToBuildOne() throws {
    let fixture = try RouteFixture()
    _ = try fixture.commitRoute()
    #expect(fixture.session.shownNote?.text == "Build one in a shipyard.")
    Language.$scoped.withValue(.de) {
        fixture.session.step()
        #expect(fixture.session.shownNote?.title == "Route braucht ein Schiff")
        #expect(fixture.session.shownNote?.text == "Baue eines in der Werft.")
    }
}

@MainActor
@Test("scenario: the note leaves once the route has a ship")
func theNoteLeavesOnceTheRouteHasAShip() throws {
    let fixture = try RouteFixture(ships: [idleShip])
    let route = try fixture.commitRoute()
    fixture.session.routeList.assignIdleShip(to: route)
    fixture.session.step()
    #expect(fixture.session.shownNote == nil)
}

@MainActor
@Test("scenario: the note leaves once the route is deleted")
func theNoteLeavesOnceTheRouteIsDeleted() throws {
    let fixture = try RouteFixture(ships: [idleShip])
    let route = try fixture.commitRoute()
    fixture.session.routeList.delete(route)
    fixture.session.step()
    #expect(fixture.session.shownNote == nil)
}

@MainActor
@Test("scenario: the route's note takes the place of the idle ship's")
func theRoutesNoteTakesThePlaceOfTheIdleShips() throws {
    let fixture = try RouteFixture(ships: [idleShip])
    fixture.session.notes.waiting = [.idleShip(idleShip.id), .question]
    fixture.session.notes.shown = SailingNote(kind: .idleShip, title: "", text: "")
    let route = try fixture.commitRoute()
    #expect(fixture.session.shownNote?.kind == .routeNeedsShip(route))
    #expect(fixture.session.notes.waiting == [.routeNeedsShip(route), .question])
}

@MainActor
@Test("scenario: bringing a good home shows no such note")
func bringingAGoodHomeShowsNoSuchNote() {
    let town = PortTown()
    town.store(12, .hops)
    town.bring(.hops)
    #expect(town.session.world.routes.count == 1)
    #expect(town.session.notes.waiting.isEmpty)
    #expect(town.session.shownNote == nil)
}
