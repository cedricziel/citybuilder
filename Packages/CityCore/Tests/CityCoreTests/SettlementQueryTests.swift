import Testing
@testable import CityCore

@Test("an island has a settlement site only while it is free to settle")
func anIslandHasASiteOnlyWhileItIsFree() {
    var world = SettlingSea.world()
    #expect(world.settlementSite(on: SettlingSea.near) == SettlingSea.nearSite)
    #expect(world.settlementSite(on: SettlingSea.far) == SettlingSea.farSite)
    #expect(world.settlementSite(on: SettlingSea.home) == nil)

    world.sendSettlers()
    #expect(world.settlementSite(on: SettlingSea.near) == SettlingSea.nearSite)
    world.sailOut()
    #expect(world.settlementSite(on: SettlingSea.near) == nil)
}

@Test("the settlers say about how many ticks they still need", arguments: [SettlingSea.dock, TileCoordinate(x: 60, y: 2)])
func theSettlersSayHowLongTheyNeed(dock: TileCoordinate) throws {
    var world = SettlingSea.world(dock: dock)
    #expect(world.settlerTicksLeft == nil)
    world.sendSettlers()
    let left = try #require(world.settlerTicksLeft)
    var sailed = 0
    while world.settlerVoyage != nil, sailed < 3000 {
        world.testRun(ticks: 1)
        sailed += 1
    }
    #expect(abs(sailed - left) <= 2, "\(sailed) sailed, \(left) said")
    #expect(world.settlerTicksLeft == nil)
}

@Test("an island no ship can get to is out of reach")
func anIslandNoShipCanGetToIsOutOfReach() {
    var world = SettlingSea.world()
    #expect(world.canSail(to: SettlingSea.near))
    #expect(!world.canSail(to: SettlingSea.home))

    world.islandGame?.islandsToSettle?[0].landingTile = nil
    #expect(!world.canSail(to: SettlingSea.near))
}
