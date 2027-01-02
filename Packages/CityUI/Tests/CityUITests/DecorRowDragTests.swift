import Foundation
import Testing
@testable import CityCore
@testable import CityUI

// Dragging a row. Spec: `platform-shells` / A row with one finger, The row says what it costs,
// Undo for decorations.

private func at(_ x: Int, _ y: Int) -> TileCoordinate {
    TileCoordinate(x: x, y: y)
}

@MainActor
private func makeSession(funds: Int64 = 2000) -> GameSession {
    var world = World.fixtureWithTerrain(width: 24, height: 24, fill: .grass, seed: 1)
    world.camera = Camera(centerX: 12, centerY: 12, zoom: 1)
    world.economy.balance = funds
    let session = GameSession(world: world)
    session.showsPhonePanels = true
    session.undoIdiom = .phone
    session.confirmsBuildingPlacement = true
    return session
}

@MainActor
private func road(_ tiles: [TileCoordinate], in session: GameSession) {
    for tile in tiles {
        session.enqueue(.place(.road, at: tile))
    }
    session.step()
}

@MainActor
private func drag(_ kind: DecorationKind, from start: TileCoordinate, to end: TileCoordinate, in session: GameSession) {
    session.selectedTool = .decorate(kind)
    session.handleDrag(at: start)
    session.handleDrag(at: end)
}

@MainActor
@Test("scenario: an avenue shows six trees and its price, and lifting places them with one command")
func anAvenue() {
    let session = makeSession()
    road((2 ... 6).map { at($0, 5) }, in: session)

    drag(.tree, from: at(2, 5), to: at(6, 5), in: session)
    #expect(session.ghostState()?.row.count == 6)
    #expect(session.areaCountCapsule?.text == "6 trees · $150")
    #expect(session.areaCountCapsule?.tone == .placing)
    #expect(session.world.pendingCommands.isEmpty)

    session.handleDragEnd(completed: true)
    // The step Undo takes back, then the one command for the row.
    #expect(session.world.pendingCommands.count == 2)
    session.step()
    #expect(session.world.decorations?.anchors(of: .tree).count == 6)
    #expect(session.ghostState() == nil)
    #expect(session.areaCountCapsule == nil)
    #expect(session.undoPill?.tiles == 6)
}

@MainActor
@Test("an armed piece's drag draws a row, so it leaves the camera alone; the dear two still pan")
func aRowDragDoesNotPan() {
    let session = makeSession()
    session.selectedTool = .decorate(.hedge)
    #expect(!session.allowsCameraPan)
    session.selectedTool = .decorate(.fountain)
    #expect(session.allowsCameraPan)
}

@MainActor
@Test("scenario: tiles that are taken are left out of the row without a message")
func takenTilesAreLeftOut() {
    let session = makeSession()
    road([at(4, 3)], in: session)

    drag(.hedge, from: at(2, 3), to: at(6, 3), in: session)

    #expect(session.ghostState()?.row == [at(2, 3), at(3, 3), at(5, 3), at(6, 3)])
    #expect(session.hud.rejectionMessage(at: Date()) == nil)
}

@MainActor
@Test("scenario: four of six trees with $110, and the label says it is all the money")
func theMoneyRunsOut() {
    let session = makeSession()
    road((2 ... 6).map { at($0, 5) }, in: session)
    session.world.economy.balance = 110

    drag(.tree, from: at(2, 5), to: at(6, 5), in: session)

    #expect(session.ghostState()?.row.count == 4)
    #expect(session.areaCountCapsule?.text == "4 trees · that's all your money")
}

@MainActor
@Test("with money for not one piece the label says so, nothing shows and lifting is silent")
func noMoneyAtAll() {
    let session = makeSession(funds: 5)

    drag(.hedge, from: at(2, 3), to: at(6, 3), in: session)
    #expect(session.ghostState() == nil)
    #expect(session.areaCountCapsule?.text == "Not enough money")
    #expect(session.areaCountCapsule?.tone == AreaCountCapsuleModel.Tone.none)

    session.handleDragEnd(completed: true)
    #expect(session.world.pendingCommands.isEmpty)
    #expect(session.hud.rejectionMessage(at: Date()) == nil)
}

@MainActor
@Test("scenario: a second finger takes the row away")
func aSecondFinger() {
    let session = makeSession()

    drag(.hedge, from: at(2, 3), to: at(6, 3), in: session)
    session.handleDragEnd(completed: false)

    #expect(session.ghostState() == nil)
    #expect(session.world.pendingCommands.isEmpty)
}

@MainActor
@Test("picking another tool drops the row")
func anotherToolDropsTheRow() {
    let session = makeSession()

    drag(.hedge, from: at(2, 3), to: at(6, 3), in: session)
    session.selectedTool = .demolish
    session.handleDragEnd(completed: true)

    #expect(session.world.pendingCommands.isEmpty)
}

@MainActor
@Test("scenario: select sets the start of a row on Apple TV and a second select its end")
func twoSelectsOnTheRemote() {
    let session = makeSession()
    session.confirmsBuildingPlacement = true
    session.selectedTool = .decorate(.hedge)
    var mapper = RemoteInputMapper()
    let start = session.reticleTile

    _ = mapper.selectRow(session: session)
    #expect(session.world.pendingCommands.isEmpty)
    #expect(session.ghostState()?.row == [start])
    for _ in 0 ..< 4 {
        let previous = session.reticleTile
        session.stepCamera(.right)
        mapper.paintAfterClick(from: previous, session: session)
    }
    #expect(session.ghostState()?.row.count == 5)

    _ = mapper.selectRow(session: session)
    session.step()
    #expect(session.world.decorations?.anchors(of: .hedge).count == 5)
}

@MainActor
@Test("Back takes a started row away and keeps the piece armed")
func backDropsTheRow() {
    let session = makeSession()
    session.selectedTool = .decorate(.hedge)
    var mapper = RemoteInputMapper()
    _ = mapper.selectRow(session: session)

    _ = mapper.back(session: session)

    #expect(session.ghostState() == nil)
    #expect(session.selectedTool == .decorate(.hedge))
}
