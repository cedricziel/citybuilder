import Testing
@testable import CityCore

// Scenarios from openspec/changes/join-roads-as-drawn (road-network /
// A building uses any road beside it): each user of the lookup, with a
// dead stub on the side the scan finds first.

/// A dead tile north of a building anchored at `anchor`, found before any
/// road south of it.
private func stub(northOf anchor: TileCoordinate, in world: inout World) {
    layRoads([TileCoordinate(x: anchor.x, y: anchor.y - 1)], in: &world)
}

private func put(
    _ kind: BuildingKind, at anchor: TileCoordinate, stubbed: Bool = true, in world: inout World
) -> EntityID {
    if stubbed { stub(northOf: anchor, in: &world) }
    return SignatureFixture.inject(kind, at: anchor, in: &world)
}

@Test("a stubbed workshop is supplied from storage")
func stubbedWorkshopIsSupplied() {
    var world = joinedWorld()
    layRoads(row(5, 0 ... 20), in: &world)
    let store = put(.warehouse, at: TileCoordinate(x: 14, y: 2), in: &world)
    world.stockpiles[store]?.deposit(.wood, amount: 4)
    let sawmill = put(.sawmill, at: TileCoordinate(x: 3, y: 3), in: &world)
    world.tick()
    #expect(world.carriers.values.contains { $0.mission.destination == sawmill })
}

@Test("a stubbed construction site gets its materials")
func stubbedSiteGetsItsMaterials() {
    var world = joinedWorld()
    layRoads(row(5, 0 ... 20), in: &world)
    let farm = put(.sawmill, at: TileCoordinate(x: 3, y: 3), stubbed: false, in: &world)
    world.stockpiles[farm]?.deposit(.planks, amount: 1)
    stub(northOf: TileCoordinate(x: 10, y: 3), in: &world)
    let site = SignatureFixture.inject(.sawmill, at: TileCoordinate(x: 10, y: 3), in: &world, state: .constructing)
    world.buildings[site]?.constructionState = .waitingForMaterials
    world.tick()
    #expect(world.carriers.values.contains { $0.mission.destination == site })
}

@Test("a stubbed market hub restocks")
func stubbedHubRestocks() {
    var world = joinedWorld()
    layRoads(row(5, 0 ... 20), in: &world)
    let store = put(.warehouse, at: TileCoordinate(x: 14, y: 2), in: &world)
    world.stockpiles[store]?.deposit(.food, amount: 20)
    let hub = put(.marketplace, at: TileCoordinate(x: 6, y: 3), in: &world)
    let house = put(.house, at: TileCoordinate(x: 2, y: 3), in: &world)
    var residents = HousePopulation()
    residents.population = 4
    world.populations[house] = residents
    var events: [WorldEvent] = []
    world.spawnRestockCarriers(service: world.hubService(), events: &events)
    #expect(world.carriers.values.contains { $0.mission.destination == hub })
}

@Test("a stubbed caravanserai gets its export good")
func stubbedCaravanseraiIsSupplied() {
    var world = joinedWorld()
    layRoads(row(5, 0 ... 20), in: &world)
    let store = put(.warehouse, at: TileCoordinate(x: 14, y: 2), in: &world)
    world.stockpiles[store]?.deposit(.food, amount: 20)
    let caravanserai = put(.caravanserai, at: TileCoordinate(x: 6, y: 2), in: &world)
    world.buildings[caravanserai]?.exportGood = .food
    var events: [WorldEvent] = []
    world.spawnExportCarriers(tileToIsland: world.tileToIslandMap(), events: &events)
    #expect(world.carriers.values.contains { $0.mission.destination == caravanserai })
}

@Test("a stubbed fire watch answers a stubbed house")
func stubbedFireWatchAnswers() {
    var world = joinedWorld()
    layRoads(row(5, 0 ... 12), in: &world)
    let watch = put(.fireWatch, at: TileCoordinate(x: 2, y: 4), in: &world)
    let house = put(.house, at: TileCoordinate(x: 8, y: 3), in: &world)
    guard let from = world.buildings[watch], let to = world.buildings[house] else {
        Issue.record("not placed")
        return
    }
    #expect(world.fireWatchCovers(from, to))
    #expect(world.fireWatchCover(of: from) == 1)
}

@Test("a stubbed store can send an order's goods")
func stubbedStoreCanSendAnOrder() {
    var world = joinedWorld()
    layRoads(row(6, 0 ... 20), in: &world)
    let center = put(.townCenter, at: TileCoordinate(x: 2, y: 3), in: &world)
    let store = put(.warehouse, at: TileCoordinate(x: 14, y: 3), in: &world)
    #expect(world.crownReachableStores().map(\.id).sorted { $0.raw < $1.raw } == [center, store])
}

@Test("a stubbed port gathers for its home route")
func stubbedPortGathers() {
    var world = joinedWorld()
    layRoads(row(5, 0 ... 20), in: &world)
    let port = put(.port, at: TileCoordinate(x: 3, y: 2), in: &world)
    let store = put(.warehouse, at: TileCoordinate(x: 14, y: 2), in: &world)
    world.stockpiles[store]?.deposit(.wood, amount: 20)
    let route = RouteID(raw: 500)
    world.routes[route] = Route(
        id: route, waypoints: [.port(id: port)], manifest: [port: [.loadUpTo(good: .wood, qty: 10)]], speed: Fixed(1), state: .active,
        isHomeRoute: true
    )
    #expect(world.buildings[port].map { world.homeStores(of: $0).map(\.id) } == [port, store])
    var events: [WorldEvent] = []
    world.spawnHomeRouteCarriers(service: world.hubService(), events: &events)
    #expect(world.carriers.values.contains { $0.mission.destination == port })
}

@Test("the market fills the stores on a stubbed center's road first")
func marketFillsTheReachedStoreFirst() {
    var world = joinedWorld()
    layRoads(row(6, 0 ... 20), in: &world)
    let center = put(.townCenter, at: TileCoordinate(x: 2, y: 3), in: &world)
    let apart = SignatureFixture.inject(.warehouse, at: TileCoordinate(x: 8, y: 12), in: &world)
    let reached = put(.warehouse, at: TileCoordinate(x: 14, y: 3), in: &world)
    while (world.stockpiles[center]?.deposit(.wood, amount: 100) ?? 0) > 0 {}
    var events: [WorldEvent] = []
    world.applyMarketTrade(.bought, .wood, 2, at: center, events: &events)
    #expect(world.held(.wood, in: reached) == 2)
    #expect(world.held(.wood, in: apart) == 0)
}
