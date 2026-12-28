import Foundation
import Testing
@testable import CityCore

// #803: a warehouse, granary or marketplace on a road that reaches nothing says so.
// Spec: `warehouses-and-logistics` / Buildings report why they are idle.

/// Two roads along y = 3, apart: the west one over x 0 to 20, the east one from x 24.
private func twoRoads() -> World {
    var world = joinedWorld(width: 44, height: 9)
    layRoads(row(3, 0 ... 20) + row(3, 24 ... 43), in: &world)
    return world
}

/// `kind` just north of the roads, or well away from them without one.
@discardableResult
private func build(
    _ kind: BuildingKind, at x: Int, joined: Bool = true, owner: Owner = .player, food: Int = 0, in world: inout World
) -> EntityID {
    let y = joined ? 3 - BuildingCatalog.spec(for: kind).footprint.height : 6
    let id = addOperational(kind, at: TileCoordinate(x: x, y: y), owner: owner, in: &world)
    if food > 0 {
        world.stockpiles[id]?.deposit(.food, amount: food)
    }
    return id
}

private func hungryHouse(at x: Int, in world: inout World) {
    addOperational(.house, at: TileCoordinate(x: x, y: 4), residents: 4, in: &world)
}

private func isRestocked(_ hub: EntityID, in world: World) -> Bool {
    var world = world
    world.tick()
    return world.carriers.values.contains {
        if case let .retrieve(_, _, _, to) = $0.mission { to == hub } else { false }
    }
}

// MARK: - Warehouse and granary

@Test("scenario: a store cut off from the town says so", arguments: [BuildingKind.warehouse, .granary])
func scenarioAStoreCutOffFromTheTownSaysSo(kind: BuildingKind) {
    var world = twoRoads()
    build(.townCenter, at: 0, in: &world)
    build(.farm, at: 26, in: &world)
    build(.warehouse, at: 30, in: &world)
    let store = build(kind, at: 36, in: &world)
    #expect(world.buildingIssues()[store] == .noRoadToTown)
}

@Test("a store joined to the town center, a marketplace or a port is quiet", arguments: [
    BuildingKind.townCenter, .marketplace, .port
])
func aStoreJoinedToTheTownIsQuiet(kind: BuildingKind) {
    var world = twoRoads()
    build(kind, at: 0, in: &world)
    let store = build(.warehouse, at: 12, in: &world)
    #expect(world.buildingIssues()[store] == nil)
}

@Test("scenario: on a colony without a town center, a store joined to the port is quiet")
func scenarioOnAColonyAStoreJoinedToThePortIsQuiet() {
    var world = twoRoads()
    let apart = build(.warehouse, at: 36, in: &world)
    build(.port, at: 0, in: &world)
    let joined = build(.warehouse, at: 12, in: &world)
    #expect(world.buildingIssues()[joined] == nil)
    #expect(world.buildingIssues()[apart] == .noRoadToTown)
}

@Test("a store or marketplace without a road says so", arguments: [BuildingKind.warehouse, .granary, .marketplace])
func aStoreWithoutARoadSaysSo(kind: BuildingKind) {
    var world = twoRoads()
    let store = build(kind, at: 6, joined: false, in: &world)
    #expect(world.buildingIssues()[store] == .noRoad)
}

@Test("a rival's cut-off buildings say nothing", arguments: [BuildingKind.warehouse, .marketplace])
func aRivalsCutOffBuildingsSayNothing(kind: BuildingKind) {
    var world = twoRoads()
    let apart = build(kind, at: 6, owner: .rival(1), in: &world)
    let roadless = build(kind, at: 14, joined: false, owner: .rival(1), in: &world)
    #expect(world.buildingIssues()[apart] == nil)
    #expect(world.buildingIssues()[roadless] == nil)
}

// MARK: - Marketplace

/// A source beside a marketplace with a hungry house.
struct MarketSource: CustomTestStringConvertible {
    let kind: BuildingKind
    var joined = true
    var owner = Owner.player
    let accepted: Bool

    var testDescription: String {
        "\(kind) of \(owner), \(joined ? "on" : "off") the market's road"
    }
}

@Test("the message and the restock carriers agree on a source", arguments: [
    MarketSource(kind: .warehouse, accepted: true),
    MarketSource(kind: .granary, accepted: true),
    MarketSource(kind: .port, accepted: true),
    MarketSource(kind: .townCenter, accepted: true),
    MarketSource(kind: .marketplace, accepted: true),
    MarketSource(kind: .warehouse, joined: false, accepted: false),
    MarketSource(kind: .marketplace, joined: false, accepted: false),
    MarketSource(kind: .warehouse, owner: .rival(1), accepted: false)
])
func theMessageAndTheRestockCarriersAgree(source: MarketSource) {
    var world = twoRoads()
    let market = build(.marketplace, at: 0, in: &world)
    hungryHouse(at: 0, in: &world)
    build(source.kind, at: source.joined ? 16 : 30, owner: source.owner, food: 10, in: &world)
    #expect(isRestocked(market, in: world) == source.accepted)
    #expect((world.buildingIssues()[market] == .nothingToStock) == !source.accepted)
}

@Test func anotherMarketplaceWithNothingToSpareStocksNothing() {
    var world = twoRoads()
    let empty = build(.marketplace, at: 0, in: &world)
    let other = build(.marketplace, at: 16, in: &world)
    hungryHouse(at: 0, in: &world)
    #expect(world.buildingIssues()[empty] == .nothingToStock)
    #expect(world.buildingIssues()[other] == .nothingToStock)

    // What the other holds is for the house beside it.
    world.stockpiles[other]?.deposit(.food, amount: 1)
    hungryHouse(at: 16, in: &world)
    #expect(!isRestocked(empty, in: world))
    #expect(world.buildingIssues()[empty] == .nothingToStock)
}

@Test func aStoreBesideAnEmptyMarketplaceStillStocksIt() {
    var world = twoRoads()
    let market = build(.marketplace, at: 0, in: &world)
    build(.marketplace, at: 8, in: &world)
    build(.warehouse, at: 16, in: &world)
    #expect(world.buildingIssues()[market] == nil)
}

@Test("a marketplace joined to a workshop for the houses is quiet")
func aMarketplaceJoinedToAWorkshopForTheHousesIsQuiet() {
    var world = twoRoads()
    let market = build(.marketplace, at: 0, in: &world)
    build(.lumberjackHut, at: 8, in: &world)
    #expect(world.buildingIssues()[market] == .nothingToStock)

    build(.farm, at: 12, in: &world)
    #expect(world.buildingIssues()[market] == nil)
}

// MARK: - The way to build

@Test("the way offered to a cut-off store or marketplace leads to what it lacks", arguments: [
    (BuildingKind.warehouse, BuildingKind.townCenter),
    (.granary, .townCenter),
    (.marketplace, .townCenter),
    (.marketplace, .farm)
])
func theWayOfferedLeadsToWhatItLacks(kind: BuildingKind, target: BuildingKind) {
    var world = twoRoads()
    build(target, at: 16, in: &world)
    let store = build(kind, at: 26, in: &world)
    let gap = world.roadGap(of: store)
    #expect(gap?.target.kind == target)
    #expect(gap?.tiles.isEmpty == false)
}
