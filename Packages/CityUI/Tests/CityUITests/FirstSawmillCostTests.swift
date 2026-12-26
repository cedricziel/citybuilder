import CoreGraphics
import Foundation
import Testing
@testable import CityCore
@testable import CityUI

// Spec: `platform-shells` / A first sawmill's cost is shown as it is.

private let spot = TileCoordinate(x: 6, y: 4)

/// A town whose center holds 4 wood and no plank.
private func town(sawmills: Int = 0) -> World {
    var (world, hub) = marketStrip()
    world.testMaterialCredits = [:]
    world.stockpiles[hub]?.deposit(.wood, amount: 4)
    for index in 0 ..< sawmills {
        placeOperational(.sawmill, at: TileCoordinate(x: 20 + index * 3, y: 4), in: &world)
    }
    return lookingNamed(world, at: spot)
}

@MainActor
private func pendingSawmill(in world: World) -> GameSession {
    let session = GameSession(world: world)
    session.confirmsBuildingPlacement = true
    session.beginPendingPlacement(kind: .sawmill, at: spot)
    return session
}

@MainActor
struct FirstSawmillCostTests {
    @Test("scenario: The build tray before the first sawmill", arguments: [0, 1])
    func buildTray(sawmills: Int) throws {
        let session = GameSession(world: town(sawmills: sawmills))
        let tile = try #require(session.buildTrayTiles.first { $0.kind == .sawmill })
        #expect(tile.isMissingGoods == (sawmills > 0))
    }

    @Test("scenario: The placement bar of the first sawmill")
    func firstBar() {
        #expect(pendingSawmill(in: town()).placementBar?.materials.map(\.good) == [.wood])
    }

    @Test("scenario: The placement bar of the second")
    func secondBar() {
        let materials = pendingSawmill(in: town(sawmills: 1)).placementBar?.materials
        #expect(Set(materials?.map(\.good) ?? []) == [.wood, .planks])
    }

    @Test("scenario: A waiting first sawmill's card")
    func waitingCard() {
        var world = town()
        let site = placeOperational(.sawmill, at: spot, in: &world)
        world.buildings[site]?.state = .constructing
        world.buildings[site]?.constructionState = .waitingForMaterials
        world.buildings[site]?.waivedMaterials = [.planks: 1]

        let session = GameSession(world: world)
        session.selectedTile = spot
        #expect(session.inspector.siteWait?.lines.map(\.good) == [.wood])

        let snapshot = world.snapshot()
        let island = snapshot.island(at: spot)
        #expect(StocksGoodPage(good: .planks, snapshot: snapshot, island: island).waiting == nil)
        #expect(StocksGoodPage(good: .wood, snapshot: snapshot, island: island).waiting?.text == "1 building site waits for 4 wood")
    }
}
