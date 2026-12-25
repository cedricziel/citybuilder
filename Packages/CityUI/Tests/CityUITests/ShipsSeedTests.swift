import CityCore
import Testing
@testable import CityUI

/// `-uiTestSeedShips`: the game task 6.5 looks at "Ships & islands" with.
struct ShipsSeedTests {
    private func seeded(ticks: Int) throws -> World {
        var world = try #require(UITestSeed.world(fromArguments: ["app", "-uiTestSeedShips"]))
        for _ in 0 ..< ticks {
            _ = world.tick()
        }
        return world
    }

    @Test("The ship seed lists many ships in every state, a wish and rival towns")
    func listsEveryKindOfRow() throws {
        let world = try seeded(ticks: 5)
        let list = ShipsList.make(world: world, routes: [])

        #expect(list.ships.count == 12)
        #expect(list.ships.filter { $0.stop != nil }.count == 3)
        #expect(list.ships.contains { $0.detail.hasPrefix(GameText.string("routes.paused")) })
        #expect(list.ships.contains { $0.detail == GameText.string("ships.turningBack") })
        #expect(list.ships.contains { $0.detail == GameText.string("ships.atAnchor") })
        #expect(list.wish != nil)
        #expect(list.islands.contains { $0.rivalColour != nil })
    }

    @Test("The ship seed's islands carry the longest German names")
    func longNames() throws {
        let names = try ShipsList.make(world: seeded(ticks: 0), routes: []).islands.map(\.name)

        for name in ["Yarrowmoor", "Petrelroost", "Hawkroost", "Lanternfast"] {
            #expect(names.contains(GameText.townName(name)), "\(name) is not listed")
        }
    }

    @Test("The seeded ships keep sailing: after 600 ticks all are listed, the wish is open and no route broke")
    func staysListed() throws {
        let world = try seeded(ticks: 600)
        let list = ShipsList.make(world: world, routes: [])

        #expect(list.ships.count == 12)
        #expect(list.wish != nil)
        #expect(!world.routes.values.contains { $0.state.isBroken })
    }

    @Test("The list opens with the game only when asked")
    func opensTheList() {
        #expect(UITestSeed.opensShips(fromArguments: ["app", "-uiTestOpenShips"]))
        #expect(!UITestSeed.opensShips(fromArguments: ["app", "-uiTestSeedShips"]))
    }
}
