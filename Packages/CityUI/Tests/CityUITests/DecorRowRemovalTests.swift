import Foundation
import Testing
@testable import CityCore
@testable import CityUI

// Removing with a drag. Spec: `platform-shells` / Removing a row.

private func at(_ x: Int, _ y: Int) -> TileCoordinate {
    TileCoordinate(x: x, y: y)
}

@MainActor
private func makeSession(phone: Bool = true, pieces: [(DecorationKind, [TileCoordinate])], roads: [TileCoordinate] = []) -> GameSession {
    var world = World.fixtureWithTerrain(width: 24, height: 24, fill: .grass, seed: 1)
    world.camera = Camera(centerX: 12, centerY: 12, zoom: 1)
    world.economy.balance = 2000
    for tile in roads {
        world.enqueue(.place(.road, at: tile))
    }
    for (kind, tiles) in pieces {
        world.enqueue(.decorate(kind, at: tiles))
    }
    _ = world.tick()
    let session = GameSession(world: world)
    session.showsPhonePanels = phone
    session.confirmsRoadDemolish = phone
    session.selectedTool = .demolish
    return session
}

@MainActor
private func drag(_ tiles: [TileCoordinate], in session: GameSession, completed: Bool = true) {
    for tile in tiles {
        session.handleDrag(at: tile)
    }
    session.handleDragEnd(completed: completed)
}

private let trees = (2 ... 7).map { at($0, 3) }

@MainActor
@Test("scenario: six trees on iPhone are asked about once, and nothing is gone before the answer")
func sixTreesAreAsked() {
    let session = makeSession(pieces: [(.tree, trees)])

    for tile in trees {
        session.handleDrag(at: tile)
    }
    #expect(session.areaOfEffect()?.tiles == Set(trees))
    session.handleDragEnd(completed: true)

    #expect(session.demolishRequest?.title == "Remove 6 trees?")
    #expect(session.demolishRequest?.message == "You get all $150 back.")
    #expect(session.demolishRequest?.confirmTitle == "Remove")
    #expect(session.demolishRequest?.cancelTitle == "Keep")
    #expect(session.world.pendingCommands.isEmpty)
    #expect(session.areaOfEffect()?.tiles == Set(trees))

    session.confirmDemolish()
    session.step()
    #expect(session.world.decorations == nil)
    #expect(session.world.economy.balance == 2000)
}

@MainActor
@Test("scenario: roads and trees in one drag are one question that names both")
func roadsAndTreesAreOneQuestion() {
    let roads = (2 ... 4).map { at($0, 5) }
    let session = makeSession(pieces: [(.tree, [at(5, 5), at(6, 5)])], roads: roads)

    drag(roads + [at(5, 5), at(6, 5)], in: session)

    #expect(session.demolishRequest?.title == "Remove 3 road tiles and 2 trees?")
    #expect(session.demolishRequest?.message == "You get $56 back.")
    #expect(session.demolishRequest?.confirmTitle == "Remove")
    #expect(session.demolishRequest?.cancelTitle == "Cancel")
    session.confirmDemolish()
    session.step()
    #expect(session.world.decorations == nil)
    #expect(roads.allSatisfy { session.world.occupiedTiles[$0] == nil })
}

@MainActor
@Test("several kinds are each named, the paving under a lamp among them")
func everyKindIsNamed() {
    let session = makeSession(pieces: [(.paving, [at(2, 3)]), (.lamp, [at(2, 3)]), (.tree, [at(3, 3), at(4, 3)])])

    drag([at(2, 3), at(3, 3), at(4, 3)], in: session)

    #expect(session.demolishRequest?.title == "Remove 1 paving tile, 2 trees and 1 lamp?")
}

@MainActor
@Test("scenario: a single piece crossed by a drag goes at once")
func oneTreeGoesAtOnce() {
    let session = makeSession(pieces: [(.tree, [at(3, 3)])])

    drag([at(2, 3), at(3, 3), at(4, 3)], in: session)

    #expect(session.demolishRequest == nil)
    session.step()
    #expect(session.world.decorations == nil)
    #expect(session.hud.rejectionMessage(at: Date()) == "Tree removed · $25 back")
}

@MainActor
@Test("a drag taken away, or a question answered with Keep, leaves everything")
func nothingGoesWithoutAYes() {
    let session = makeSession(pieces: [(.tree, trees)])

    drag(trees, in: session, completed: false)
    #expect(session.demolishRequest == nil)
    #expect(session.areaOfEffect() == nil)

    drag(trees, in: session)
    session.cancelDemolish()
    session.step()
    #expect(session.world.decorations?.anchors(of: .tree) == trees)
}

@MainActor
@Test("scenario: on the Mac the hedge goes as the pointer crosses it, and the sawmill stays")
func theMacRemovesAsItGoes() {
    let session = makeSession(phone: false, pieces: [(.hedge, [at(2, 3)])])
    session.enqueue(.place(.sawmill, at: at(4, 3)))
    session.world.economy.balance = 2000
    session.step()
    let buildings = session.world.buildings.count

    drag([at(2, 3), at(3, 3), at(4, 3)], in: session)
    session.step()

    #expect(session.world.decorations == nil)
    #expect(session.world.buildings.count == buildings)
    #expect(session.demolishRequest == nil)
}

@MainActor
@Test("crossing two tiles of a fountain takes it once")
func aFountainGoesOnce() {
    let session = makeSession(phone: false, pieces: [(.fountain, [at(2, 2)])])

    drag([at(2, 2), at(3, 2)], in: session)

    let clears = session.world.pendingCommands.filter { if case .clearDecorations = $0 { true } else { false } }
    #expect(clears.count == 1)
}
