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
@Test("scenario: an avenue")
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
@Test("scenario: a hedge on grass")
func aHedgeOnGrass() {
    let session = makeSession()

    drag(.hedge, from: at(2, 3), to: at(6, 3), in: session)
    session.handleDragEnd(completed: true)
    session.step()

    #expect(session.world.decorations?.anchors(of: .hedge) == (2 ... 6).map { at($0, 3) })
}

@MainActor
@Test("scenario: a square")
func aSquare() {
    let session = makeSession()

    drag(.paving, from: at(2, 3), to: at(5, 5), in: session)
    session.handleDragEnd(completed: true)
    session.step()

    #expect(session.world.decorations?.pavedTiles.count == 12)
    #expect(session.world.economy.balance == 2000 - 120)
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
@Test("tiles that are taken are left out of the row without a message")
func takenTilesAreLeftOut() {
    let session = makeSession()
    road([at(4, 3)], in: session)

    drag(.hedge, from: at(2, 3), to: at(6, 3), in: session)

    #expect(session.ghostState()?.row == [at(2, 3), at(3, 3), at(5, 3), at(6, 3)])
    #expect(session.hud.rejectionMessage(at: Date()) == nil)
}

@MainActor
@Test("scenario: not enough money")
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
@Test("scenario: a second finger")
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
@Test("scenario: on apple tv")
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

@MainActor
@Test("two selects on the same free tile place exactly one piece on Apple TV")
func twoSelectsPlaceOne() {
    let session = makeSession()
    session.selectedTool = .decorate(.hedge)
    var mapper = RemoteInputMapper()

    _ = mapper.selectRow(session: session)
    _ = mapper.selectRow(session: session)
    session.step()

    #expect(session.world.decorations?.anchors(of: .hedge) == [session.reticleTile])
}

@MainActor
@Test("two selects on a road tile place no more than its two sides")
func twoSelectsOnARoad() {
    let session = makeSession()
    var mapper = RemoteInputMapper()
    road((-1 ... 1).map { at(session.reticleTile.x + $0, session.reticleTile.y) }, in: session)
    session.selectedTool = .decorate(.tree)

    _ = mapper.selectRow(session: session)
    _ = mapper.selectRow(session: session)
    session.step()

    let tile = session.reticleTile
    #expect(session.world.decorations?.anchors(of: .tree) == [at(tile.x, tile.y - 1), at(tile.x, tile.y + 1)])
}

@Test("the Apple TV says what select does with a row, before and after its start")
func theRemoteHintsSpeakOfTheRow() {
    let hedge = BuildTool.decorate(.hedge)
    #expect(ToolStripText.hint(for: hedge, idiom: .tv) == "Click to start a row")
    #expect(ToolStripText.hint(for: hedge, idiom: .tv, draggingRow: true) == "Click to end the row · Back drops it")
    // The dear two stand one at a time.
    #expect(ToolStripText.hint(for: .decorate(.statue), idiom: .tv) == GameText.string("tool.placeTV", "statue"))
}
