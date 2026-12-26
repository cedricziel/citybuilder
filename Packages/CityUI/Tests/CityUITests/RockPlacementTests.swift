import Testing
@testable import CityCore
@testable import CityUI

// platform-shells / Rock rejection message (openspec/changes/keep-rock-for-mines).

private let rock = TileCoordinate(x: 10, y: 10)
private let meadow = TileCoordinate(x: 20, y: 20)
private let message = "Rock is kept for mines"

@MainActor
private func session() -> GameSession {
    var world = World.fixtureWithTerrain(width: 30, height: 30, fill: .grass, seed: 1)
    world.economy.credit(10000)
    world.terrainGrid[rock.y * 30 + rock.x] = .mountain
    let session = GameSession(world: world)
    session.hideFirstSteps()
    session.selectTool(.place(.house))
    return session
}

@Test("scenario: rock message")
func scenarioRockMessage() {
    #expect(PlacementRejectionText.message(for: .rockKeptForMines) == message)
    #expect(GameText.string("placement.rockKeptForMines", in: .de) == "Fels ist für Minen reserviert")
}

@MainActor
@Test("scenario: a waiting building names the rock")
func scenarioAWaitingBuildingNamesTheRock() {
    let session = session()
    session.confirmsBuildingPlacement = true
    session.handleTap(at: rock)
    #expect(session.placementHUD?.reason == message)
    #expect(session.world.pendingCommands.isEmpty)
}

@MainActor
@Test("scenario: the tool strip names the rock", arguments: [HUDIdiom.mac, .tv])
func scenarioTheToolStripNamesTheRock(idiom: HUDIdiom) {
    let session = session()
    session.handleHover(at: rock)
    #expect(session.armedWarning(idiom: idiom) == message)
    session.handleHover(at: meadow)
    #expect(session.armedWarning(idiom: idiom) != message)
    session.selectTool(.place(.road))
    session.handleHover(at: rock)
    #expect(session.armedWarning(idiom: idiom) == nil)
}

@MainActor
@Test("on touch the tool strip leaves the rock to the waiting building")
func touchStripStaysQuietAboutRock() {
    let session = session()
    session.handleHover(at: rock)
    #expect(session.armedWarning(idiom: .phone) == nil)
}
