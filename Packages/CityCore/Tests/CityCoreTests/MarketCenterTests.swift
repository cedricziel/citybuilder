import Testing
@testable import CityCore

// Spec: `town-market` / the island's market. A card that names where to buy
// asks for it by island.

private let home = TileCoordinate(x: 0, y: 0)
private let far = TileCoordinate(x: 13, y: 0)

@Test("An island's market is at its town center")
func anIslandsMarketIsAtItsTownCenter() throws {
    let fixture = MarketFixture()
    let map = fixture.world.tileToIslandMap()
    let island = try #require(map[home])
    #expect(fixture.world.marketCenter(onIsland: island, tileToIsland: map)?.id == fixture.townCenter)
}

@Test("An island without a town center has no market")
func anIslandWithoutATownCenterHasNoMarket() throws {
    let fixture = MarketFixture()
    let map = fixture.world.tileToIslandMap()
    let island = try #require(map[far])
    #expect(fixture.world.marketCenter(onIsland: island, tileToIsland: map) == nil)
}

@Test("A town center still being built is no market yet")
func aTownCenterStillBeingBuiltIsNoMarket() throws {
    var fixture = MarketFixture()
    fixture.world.buildings[fixture.townCenter]?.state = .constructing
    let map = fixture.world.tileToIslandMap()
    let island = try #require(map[home])
    #expect(fixture.world.marketCenter(onIsland: island, tileToIsland: map) == nil)
}
