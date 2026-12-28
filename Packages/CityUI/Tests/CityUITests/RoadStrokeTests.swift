import Foundation
import Testing
@testable import CityCore
@testable import CityUI

// A road drag stays joined. Spec: `platform-shells` / A road drag stays joined,
// A stopped road drag says why.

@MainActor
private final class Refusals: HapticPlaying {
    var count = 0
    var isQuiet: Bool {
        count < 1
    }

    func play(_ feedback: HapticFeedback) {
        if feedback == .refused { count += 1 }
    }
}

private func tile(_ x: Int, _ y: Int) -> TileCoordinate {
    TileCoordinate(x: x, y: y)
}

/// Grass with a 2 × 2 building at each anchor, and roads already there.
@MainActor
private func stroke(
    buildings: [TileCoordinate] = [], roads: [TileCoordinate] = [], balance: Int64 = 1000
) -> (GameSession, Refusals) {
    var world = World.fixtureWithTerrain(width: 8, height: 8, fill: .grass, seed: 1)
    buildings.forEach { world.enqueue(.place(.lumberjackHut, at: $0)) }
    roads.forEach { world.enqueue(.place(.road, at: $0)) }
    world.tick()
    world.economy.balance = balance
    let session = GameSession(world: world)
    let refusals = Refusals()
    session.haptics = refusals
    session.selectTool(.place(.road))
    return (session, refusals)
}

/// Drags across `tiles` with the finger staying down, then lets the world build them.
@MainActor
private func drag(_ tiles: [TileCoordinate], in session: GameSession) {
    tiles.forEach { session.handleDrag(at: $0) }
    session.world.tick()
}

@MainActor
private func roads(in session: GameSession) -> Set<TileCoordinate> {
    Set(session.world.occupiedTiles.keys.filter { session.isOwnRoad(at: $0) })
}

@MainActor
private func message(in session: GameSession) -> String? {
    session.hud.rejectionMessage(at: Date())
}

@MainActor
@Test("scenario: the drag goes around a farm's corner")
func theDragGoesAroundACorner() {
    let (session, refusals) = stroke(buildings: [tile(2, 1)])

    drag([tile(1, 2), tile(2, 2), tile(2, 3)], in: session)

    #expect(roads(in: session) == [tile(1, 2), tile(1, 3), tile(2, 3)])
    #expect(refusals.isQuiet, "the road went round, so nothing was refused")
}

@MainActor
@Test("scenario: a drag that starts on a building")
func aDragThatStartsOnABuilding() {
    let (session, refusals) = stroke(buildings: [tile(2, 1)])

    drag([tile(2, 2), tile(2, 3), tile(2, 4), tile(2, 5)], in: session)

    #expect(roads(in: session) == [tile(2, 3), tile(2, 4), tile(2, 5)])
    #expect(refusals.count == 1)
}

@MainActor
@Test("scenario: the drag stops at a building, and says so once")
func theDragStopsAtABuilding() {
    let (session, refusals) = stroke(buildings: [tile(2, 0), tile(2, 2)])

    drag([tile(1, 2), tile(2, 2)], in: session)
    #expect(refusals.count == 1, "both ways round are built over, so it says so at once")
    #expect(message(in: session) == "Already here: \(BuildingKind.lumberjackHut.displayName)")

    drag([tile(3, 2), tile(4, 2), tile(5, 2)], in: session)
    #expect(roads(in: session) == [tile(1, 2)], "no road behind the building")
    #expect(refusals.count == 1)
}

@MainActor
@Test("a drag straight through a building says why when it gets past the corner")
func aDragStraightThroughABuilding() {
    let (session, refusals) = stroke(buildings: [tile(2, 2)])

    drag([tile(1, 2), tile(2, 2)], in: session)
    #expect(refusals.isQuiet, "the road could still go round")

    drag([tile(3, 2), tile(4, 2)], in: session)
    #expect(roads(in: session) == [tile(1, 2)])
    #expect(refusals.count == 1)
    #expect(message(in: session) == "Already here: \(BuildingKind.lumberjackHut.displayName)")
}

@MainActor
@Test("scenario: the drag goes on from the road")
func theDragGoesOnFromTheRoad() {
    let (session, refusals) = stroke(buildings: [tile(2, 0), tile(2, 2)])

    drag([tile(1, 2), tile(2, 2), tile(3, 2), tile(1, 3), tile(1, 4)], in: session)
    #expect(roads(in: session) == [tile(1, 2), tile(1, 3), tile(1, 4)])

    drag([tile(3, 4)], in: session)
    #expect(refusals.count == 1, "a tile apart from the road lays nothing")
    drag([tile(2, 2)], in: session)
    #expect(refusals.count == 2, "the stroke went on, so the next stop says why again")
}

@MainActor
@Test("scenario: money runs out during a drag", arguments: [false, true])
func moneyRunsOutDuringADrag(ticksBetween: Bool) {
    let (session, refusals) = stroke(balance: 10)

    for x in 1 ... 4 {
        session.handleDrag(at: tile(x, 1))
        if ticksBetween { session.world.tick() }
    }
    session.world.tick()

    #expect(roads(in: session) == [tile(1, 1), tile(2, 1)])
    #expect(refusals.count == 1)
    #expect(message(in: session) == "Not enough money")
}

@MainActor
@Test("the stroke goes on from the player's own road under the finger")
func theStrokeGoesOnFromAnOwnRoad() {
    let (session, _) = stroke(roads: [tile(5, 5)])

    drag([tile(1, 1), tile(5, 5), tile(5, 6)], in: session)

    #expect(roads(in: session) == [tile(1, 1), tile(5, 5), tile(5, 6)])
}

@MainActor
@Test("a new drag starts afresh")
func aNewDragStartsAfresh() {
    let (session, _) = stroke()

    drag([tile(1, 1)], in: session)
    session.handleDragEnd(completed: true)
    drag([tile(5, 5)], in: session)

    #expect(roads(in: session) == [tile(1, 1), tile(5, 5)])
}

@MainActor
@Test("a drag that ends on a tile it could still go round says why as the finger lifts")
func aDragThatEndsBlockedSaysWhy() {
    let (session, refusals) = stroke(buildings: [tile(2, 2)])

    drag([tile(1, 2), tile(2, 2)], in: session)
    session.handleDragEnd(completed: true)

    #expect(roads(in: session) == [tile(1, 2)])
    #expect(refusals.count == 1)
    #expect(message(in: session) == "Already here: \(BuildingKind.lumberjackHut.displayName)")
}

@MainActor
@Test("a drag taken away, or one that got round, says nothing at its end", arguments: [false, true])
func aDragThatOwesNoReasonStaysSilent(goesRound: Bool) {
    let (session, refusals) = stroke(buildings: [tile(2, 1)])

    drag([tile(1, 2), tile(2, 2)] + (goesRound ? [tile(2, 3)] : []), in: session)
    session.handleDragEnd(completed: goesRound)

    #expect(refusals.isQuiet)
}
