import Testing
@testable import CityCore
@testable import CityUI

// The house card. Spec: `platform-shells` / The house card loves the street.

private let home = TileCoordinate(x: 6, y: 6)

@MainActor
private func card(residents: UInt32, decorated: Bool) throws -> InspectorViewModel {
    var world = World.fixtureWithTerrain(width: 16, height: 16, fill: .grass, seed: 1)
    world.economy.balance = 5000
    world.enqueue(.place(.house, at: home))
    if decorated {
        for (kind, x) in [(DecorationKind.tree, 5), (.lamp, 6), (.bench, 7)] {
            world.enqueue(.decorate(kind, at: [TileCoordinate(x: x, y: 9)]))
        }
    }
    for _ in 0 ..< 30 {
        world.tick()
    }
    let house = try #require(world.occupiedTiles[home])
    var population = HousePopulation()
    population.population = residents
    world.populations[house] = population
    let session = GameSession(world: world)
    session.selectedTile = home
    return session.inspector
}

@MainActor
@Test("scenario: a pretty street")
func aPrettyStreet() throws {
    #expect(try card(residents: 3, decorated: true).frontLines.contains("They love their street."))
}

@MainActor
@Test("scenario: a plain street, and an empty house")
func aPlainStreet() throws {
    #expect(try !card(residents: 3, decorated: false).frontLines.contains("They love their street."))
    #expect(try !card(residents: 0, decorated: true).frontLines.contains("They love their street."))
}
