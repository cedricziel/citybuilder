import CityCore
import Foundation
import Testing
@testable import CityUI

@Test("scenario: inspector reports road access")
func scenarioInspectorReportsRoadAccess() {
    var world = World.fixtureWithTerrain(width: 8, height: 8, fill: .grass, seed: 1)
    let anchor = TileCoordinate(x: 2, y: 2)
    world.enqueue(.place(.house, at: anchor))
    world.tick()
    let snapshot = world.snapshot()
    let card = InspectorViewModel.make(from: snapshot, tile: anchor, buildings: snapshot.buildings)
    #expect(card.problem == "No road: connect it to a road")

    world.enqueue(.place(.road, at: TileCoordinate(x: 1, y: 2)))
    world.tick()
    let connected = world.snapshot()
    let after = InspectorViewModel.make(from: connected, tile: anchor, buildings: connected.buildings)
    #expect(after.problem != "No road: connect it to a road")
    #expect(!(after.frontLines + after.detailLines).contains { $0.hasPrefix("Road:") })
}

@Test("inspector shows a house's tier, residents and needs")
func inspectorShowsHouseTierAndNeeds() throws {
    var world = World.fixtureWithTerrain(width: 8, height: 8, fill: .grass, seed: 1)
    let anchor = TileCoordinate(x: 2, y: 2)
    world.enqueue(.place(.house, at: anchor))
    for _ in 0 ..< 30 {
        world.tick()
    }
    let house = try #require(world.occupiedTiles[anchor])
    var pop = HousePopulation()
    pop.tier = .citizens
    pop.population = 3
    pop.setSatisfied(.food, true)
    pop.setSatisfied(.planks, false)
    let snapshot = withHousePopulations(world.snapshot(), [house: pop])
    let card = InspectorViewModel.make(from: snapshot, tile: anchor, buildings: snapshot.buildings)
    #expect(card.tier == "Citizens")
    #expect(card.frontLines.contains("Residents: 3/6"))
    #expect(card.needChips.map(\.isMet) == [true, false])
    #expect(!(card.frontLines + card.detailLines).contains { $0.hasPrefix("Tier:") || $0.hasPrefix("Needs:") })
}
