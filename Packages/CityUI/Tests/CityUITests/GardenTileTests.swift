import Testing
@testable import CityCore
@testable import CityUI

// platform-shells / A garden names the island it grows on: the build tray and drawer.
// openspec/changes/add-reason-to-sail. Seed 0: the colony is Kelpwall.

@MainActor
private func session(
    islandGame: Bool = true, researched: [Tech] = [.scholarship, .feudalOrder, .cultivation], money: Int64 = 100_000,
    onColony: Bool = false
) throws -> GameSession {
    var world = World.newGame(
        layout: islandGame ? .archipelago : .singleIsland, seed: 0, culture: .northernEuropean, islandGame: islandGame
    )
    world.research = ResearchState(researched: researched)
    world.economy.balance = money
    if onColony {
        let colony = try #require(world.islands.first { $0.id == world.colonyIslandID })
        let target = World.startTarget(of: colony)
        world.camera = Camera(centerX: Double(target.x), centerY: Double(target.y), zoom: 1)
    }
    return GameSession(world: world)
}

@MainActor
private func tile(_ kind: BuildingKind, in session: GameSession) throws -> BuildTrayTile {
    try #require(session.buildTrayTiles.first { $0.kind == kind })
}

@MainActor
@Test("scenario: the tile says where")
func scenarioTheTileSaysWhere() throws {
    let session = try session()
    let hops = try tile(.hopGarden, in: session)
    #expect(hops.caption == "On Kelpwall")
    #expect(hops.namesIsland)
    #expect(!hops.showsPrice)
    #expect(!hops.isLocked)
    #expect(hops.spokenLabel == "Hop Garden, on Kelpwall")
    #expect(hops.badge == .hops)
    #expect(!hops.isMissingGoods)
    let drawer = BuildDrawerView.tileAccessibility(for: .hopGarden, in: session)
    #expect(drawer.label == "Hop Garden")
    #expect(drawer.value == "on Kelpwall")
    #expect(session.drawerCaption(for: .hopGarden) == "On Kelpwall")
}

@MainActor
@Test("the tile says where in German")
func tileSaysWhereInGerman() throws {
    let session = try session()
    try Language.$scoped.withValue(.de) {
        let hops = try tile(.hopGarden, in: session)
        #expect(hops.caption == "Auf Tangwall")
        #expect(hops.spokenLabel == "Hopfengarten, auf Tangwall")
    }
}

@MainActor
@Test("from a view over water the tile still says where")
func tileSaysWhereFromOverWater() throws {
    let session = try session()
    session.updateCamera { $0 = Camera(centerX: 0, centerY: 0, zoom: 1) }
    #expect(session.world.islandID(at: session.viewedTile) == nil)
    #expect(try tile(.hopGarden, in: session).caption == "On Kelpwall")
}

@MainActor
@Test("a garden that names its island can be picked, however poor the town")
func gardenNamingItsIslandCanBePicked() throws {
    let session = try session(money: 0)
    let hops = try tile(.hopGarden, in: session)
    #expect(!hops.isUnaffordable)
    var rail = BuildRailModel()
    rail.showTray(at: .gather, in: session)
    rail.arm(.hopGarden, in: session, keepsOpen: true)
    #expect(session.selectedTool == .place(.hopGarden))
}

@MainActor
@Test("scenario: other games keep the price")
func scenarioOtherGamesKeepThePrice() throws {
    let session = try session(islandGame: false)
    let hops = try tile(.hopGarden, in: session)
    #expect(hops.caption == "$\(BuildingCatalog.spec(for: .hopGarden).cost)")
    #expect(!hops.namesIsland)
    #expect(hops.showsPrice)
}

@MainActor
@Test("a garden keeps its price where it grows, and a building without a climate everywhere")
func priceStaysWhereTheGardenGrows() throws {
    let colony = try session(onColony: true)
    #expect(try tile(.hopGarden, in: colony).showsPrice)
    let home = try session()
    #expect(try tile(.farm, in: home).showsPrice)
}

@MainActor
@Test("a locked garden names its tech, not its island")
func lockedGardenNamesItsTech() throws {
    let hops = try tile(.hopGarden, in: session(researched: []))
    #expect(hops.isLocked)
    #expect(!hops.namesIsland)
    #expect(hops.caption == "Cultivation")
}
