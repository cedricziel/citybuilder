import Foundation
import Testing
@testable import CityCore
@testable import CityUI

// Scenarios from openspec/specs/platform-shells / Demolish asks first: on iPhone a drag
// over roads asks once for the whole stretch.

private let roads = (8 ... 10).map { TileCoordinate(x: $0, y: 8) }
private let sawmillAnchor = TileCoordinate(x: 11, y: 8)
private let ruinsTile = TileCoordinate(x: 7, y: 8)

/// Ruins, three road tiles and a sawmill in a row, with Demolish armed.
@MainActor
private func session(onPhone: Bool = true) -> GameSession {
    var world = World.fixtureWithTerrain(width: 24, height: 24, fill: .grass, seed: 1)
    let row: [(BuildingKind, TileCoordinate)] = [(.ruins, ruinsTile)] + roads.map { (.road, $0) } + [(.sawmill, sawmillAnchor)]
    for (index, (kind, anchor)) in row.enumerated() {
        let entity = EntityID(raw: UInt32(index + 1))
        world.buildings[entity] = Building(id: entity, kind: kind, anchor: anchor, state: .operational)
        for tile in BuildingCatalog.spec(for: kind).footprint.tiles(anchor: anchor) {
            world.occupiedTiles[tile] = entity
        }
    }
    world.nextEntityRaw = UInt32(row.count + 1)
    let session = GameSession(world: world)
    session.confirmsRoadDemolish = onPhone
    session.selectedTool = .demolish
    return session
}

@MainActor
private func drag(_ session: GameSession, over tiles: [TileCoordinate], completed: Bool = true) {
    tiles.forEach { session.handleDrag(at: $0) }
    session.handleDragEnd(completed: completed)
}

@MainActor
@Test("scenario: dragging over roads on iphone asks once for the stretch")
func scenarioDraggingOverRoadsOnIPhoneAsksOnceForTheStretch() throws {
    let session = session()
    roads.forEach { session.handleDrag(at: $0) }
    session.handleDrag(at: roads[1])
    #expect(session.world.pendingCommands.isEmpty)
    #expect(session.demolishRequest == nil)

    session.handleDragEnd(completed: true)
    let request = try #require(session.demolishRequest)
    #expect(request.tiles == roads)
    #expect(request.title == "Demolish 3 road tiles?")
    let refund = 3 * (BuildingCatalog.spec(for: .road).cost / 2)
    #expect(request.message == "You get \(HUDViewModel.formatMoney(refund)) back.")
    #expect(session.world.pendingCommands.isEmpty)
}

@MainActor
@Test("scenario: confirming the stretch demolishes it, cancelling keeps every road")
func scenarioConfirmingTheStretchDemolishesItCancellingKeepsEveryRoad() {
    let session = session()
    drag(session, over: roads)
    session.cancelDemolish()
    #expect(session.demolishRequest == nil)
    #expect(session.world.pendingCommands.isEmpty)

    drag(session, over: roads)
    session.confirmDemolish()
    #expect(session.demolishRequest == nil)
    #expect(session.world.pendingCommands == roads.map { .demolish(at: $0) })
}

@MainActor
@Test("a stretch of one road tile is asked for by name")
func aStretchOfOneRoadTileIsAskedForByName() {
    let session = session()
    drag(session, over: [roads[0]])
    #expect(session.demolishRequest?.title == "Demolish Road?")
}

@MainActor
@Test("a drag cut short, as by a pinch, asks nothing and removes nothing")
func aDragCutShortAsksNothingAndRemovesNothing() {
    let session = session()
    drag(session, over: roads, completed: false)
    #expect(session.demolishRequest == nil)
    #expect(session.world.pendingCommands.isEmpty)
    // Nothing is left over for the next drag.
    drag(session, over: [roads[0]])
    #expect(session.demolishRequest?.tiles == [roads[0]])
}

@MainActor
@Test("a drag still clears ruins at once and passes over a standing building")
func aDragStillClearsRuinsAtOnceAndPassesOverAStandingBuilding() {
    let session = session()
    drag(session, over: [ruinsTile] + roads + [sawmillAnchor])
    #expect(session.world.pendingCommands == [.demolish(at: ruinsTile)])
    #expect(session.demolishRequest?.tiles == roads)
}

@MainActor
@Test("scenario: the stretch is outlined until it is answered")
func scenarioTheStretchIsOutlinedUntilItIsAnswered() {
    let session = session()
    #expect(session.areaOfEffect() == nil)
    session.handleDrag(at: roads[0])
    session.handleDrag(at: roads[1])
    #expect(session.areaOfEffect()?.tiles == Set(roads.prefix(2)))
    #expect(session.areaOfEffect()?.style == .threat)
    session.handleDragEnd(completed: true)
    #expect(session.areaOfEffect()?.tiles == Set(roads.prefix(2)))
    session.cancelDemolish()
    #expect(session.areaOfEffect() == nil)
}

@MainActor
@Test("a drag away from iphone still removes roads at once")
func aDragAwayFromIPhoneStillRemovesRoadsAtOnce() {
    let session = session(onPhone: false)
    drag(session, over: roads + [sawmillAnchor])
    #expect(session.world.pendingCommands == roads.map { .demolish(at: $0) })
    #expect(session.demolishRequest == nil)
}

@MainActor
@Test("scenario: a tap on a road on iphone asks before it demolishes")
func scenarioATapOnARoadOnIPhoneAsks() throws {
    let session = session()

    session.handleTap(at: roads[0])

    #expect(session.world.pendingCommands.isEmpty)
    let request = try #require(session.demolishRequest)
    #expect(request.tiles == [roads[0]])
    #expect(request.title == "Demolish Road?")
}

@MainActor
@Test("the callout's and the tile menu's demolish of a road ask on iphone too")
func theOtherDemolishesOfARoadAskOnIPhone() {
    let session = session()
    session.selectedTool = .inspect
    session.handleTap(at: roads[0])

    session.demolishSelection()

    #expect(session.world.pendingCommands.isEmpty)
    #expect(session.demolishRequest?.tiles == [roads[0]])
}

@MainActor
@Test("a tap on a road away from iphone, and on ruins anywhere, demolishes at once", arguments: [false, true])
func aTapStillDemolishesAtOnce(onPhone: Bool) {
    let session = session(onPhone: onPhone)

    session.handleTap(at: onPhone ? ruinsTile : roads[0])

    #expect(session.demolishRequest == nil)
    #expect(session.world.pendingCommands == [.demolish(at: onPhone ? ruinsTile : roads[0])])
}
