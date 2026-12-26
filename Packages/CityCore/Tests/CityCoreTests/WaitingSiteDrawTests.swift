import Foundation
import Testing
@testable import CityCore

// Waiting building sites draw on their island's stores, before anything
// else does. Spec: `buildings-and-construction` / A waiting site draws on
// the island's stores, Waiting sites come before workshops and houses.

private struct SiteTown {
    var world: World
    let center: EntityID

    /// A grass island with a town center at (0,0) that holds `stored`, and a
    /// road along row 3 from x = 0. With `strait`, columns 14 and 15 are
    /// water, so x >= 16 is a second island.
    init(stored: [Good: Int] = [:], strait: Bool = false) {
        var world = World.fixtureWithTerrain(width: 30, height: 10, fill: .grass, seed: 1)
        world.testMaterialCredits = [:]
        world.economy.credit(100_000)
        if strait {
            for y in 0 ..< world.mapHeight {
                for x in 14 ... 15 {
                    world.terrainGrid[y * world.mapWidth + x] = .water
                }
            }
        }
        world.islands = IslandDetector.detectIslands(
            width: world.mapWidth, height: world.mapHeight, terrain: world.terrainGrid,
            mapHeightForClimate: world.mapHeight, seed: 1
        )
        center = SignatureFixture.inject(.townCenter, at: TileCoordinate(x: 0, y: 0), in: &world)
        var pile = World.newStockpile(for: .townCenter) ?? Stockpile(capacity: 0)
        for (good, amount) in stored {
            _ = pile.deposit(good, amount: amount)
        }
        world.stockpiles[center] = pile
        for x in 0 ..< 13 {
            let tile = TileCoordinate(x: x, y: 3)
            SignatureFixture.inject(.road, at: tile, in: &world)
            world.roadGraph.addRoad(at: tile)
        }
        self.world = world
    }

    mutating func addSite(
        _ kind: BuildingKind, x: Int, y: Int = 4, delivered: [Good: Int] = [:], owner: Owner = .player
    ) -> EntityID {
        let id = SignatureFixture.inject(kind, at: TileCoordinate(x: x, y: y), in: &world, state: .constructing, owner: owner)
        world.buildings[id]?.constructionState = .waitingForMaterials
        world.buildings[id]?.materialsDelivered = delivered
        return id
    }

    func delivered(_ good: Good, to site: EntityID) -> Int {
        world.buildings[site]?.materialsDelivered[good] ?? 0
    }

    func stored(_ good: Good) -> Int {
        world.stockpiles[center]?.quantity(of: good) ?? 0
    }

    func olderSiteWaits(than site: EntityID) -> Bool {
        world.buildings[site].map { world.olderSiteWaits(for: .planks, than: $0) } ?? false
    }

    func isWaiting(_ site: EntityID) -> Bool {
        world.buildings[site]?.constructionState == .waitingForMaterials
    }

    mutating func store(_ amount: Int, of good: Good) {
        _ = world.stockpiles[center]?.deposit(good, amount: amount)
    }

    /// A carrier on its way to `mission`'s destination, `steps` ticks out.
    mutating func send(_ mission: Carrier.Mission, steps: Int = 1) {
        let id = EntityID(raw: world.nextEntityRaw)
        world.nextEntityRaw &+= 1
        let path = (0 ..< steps).map { TileCoordinate(x: $0, y: 3) }
        world.carriers[id] = Carrier(id: id, path: path, mission: mission)
    }
}

@Test("scenario: bought planks finish a house")
func boughtPlanksFinishAHouse() {
    var town = SiteTown()
    let house = town.addSite(.house, x: 4)
    town.world.enqueue(.marketBuy(town.center, .planks, 4))

    let events = town.world.tick().events + town.world.tick().events

    #expect(town.delivered(.planks, to: house) == 4)
    #expect(town.world.buildings[house]?.constructionState == .actively)
    #expect(town.stored(.planks) == 0)
    #expect(events.contains(.materialsDeducted(building: house, cost: [.planks: 4])))
    #expect(events.contains(.constructionStarted(building: house)))
}

@Test("scenario: a site takes part of what it needs")
func aSiteTakesPartOfWhatItNeeds() {
    var town = SiteTown(stored: [.planks: 3])
    let house = town.addSite(.house, x: 4)

    town.world.tick()

    #expect(town.delivered(.planks, to: house) == 3)
    #expect(town.stored(.planks) == 0)
    #expect(town.isWaiting(house))
}

@Test("scenario: nothing arrives twice")
func nothingArrivesTwice() {
    var town = SiteTown(stored: [.planks: 10])
    let house = town.addSite(.house, x: 4, delivered: [.planks: 3])
    town.send(
        .deliverToConstructionSite(good: .planks, amount: 1, fromProducer: town.center, toBuilding: house), steps: 3
    )

    town.world.tick()
    #expect(town.stored(.planks) == 10)
    #expect(town.delivered(.planks, to: house) == 3)

    for _ in 0 ..< 3 {
        town.world.tick()
    }
    #expect(town.delivered(.planks, to: house) == 4)
    #expect(town.stored(.planks) == 10)
    #expect(!town.isWaiting(house))
}

@Test("scenario: another island's stores don't count")
func anotherIslandsStoresDontCount() {
    var town = SiteTown(stored: [.planks: 10], strait: true)
    let house = town.addSite(.house, x: 18)

    town.world.tick()

    #expect(town.delivered(.planks, to: house) == 0)
    #expect(town.stored(.planks) == 10)
    #expect(town.isWaiting(house))
}

@Test("scenario: an old save's site goes on")
func anOldSavesSiteGoesOn() throws {
    var town = SiteTown(stored: [.planks: 40])
    let house = town.addSite(.house, x: 4)
    let save = try JSONEncoder().encode(town.world)
    town.world = try JSONDecoder().decode(World.self, from: save)

    town.world.tick()
    town.world.tick()

    #expect(town.world.buildings[house]?.constructionState == .actively)
    #expect(town.stored(.planks) == 36)
}

@Test("scenario: a fire watch gets its wood before the sawmill")
func aFireWatchGetsItsWoodBeforeTheSawmill() {
    var town = SiteTown()
    let sawmill = SignatureFixture.inject(.sawmill, at: TileCoordinate(x: 8, y: 4), in: &town.world)
    let watch = town.addSite(.fireWatch, x: 5)
    town.send(.deliver(good: .wood, amount: 2, fromProducer: town.center, toWarehouse: town.center))

    town.world.tick()

    #expect(town.delivered(.wood, to: watch) == 2)
    #expect(town.stored(.wood) == 0)
    #expect(!town.world.carriers.values.contains { $0.mission.destination == sawmill })
}

@Test("scenario: houses wait for a site")
func housesWaitForASite() {
    var town = SiteTown()
    let home = SignatureFixture.inject(.house, at: TileCoordinate(x: 6, y: 1), in: &town.world)
    var people = HousePopulation()
    people.tier = .citizens
    people.population = 4
    town.world.populations[home] = people
    let site = town.addSite(.house, x: 4)
    town.world.enqueue(.marketBuy(town.center, .planks, 4))

    town.world.tick()

    #expect(town.delivered(.planks, to: site) == 4)
    #expect(town.world.porters.isEmpty)
}

@Test("scenario: the older site comes first")
func theOlderSiteComesFirst() {
    var town = SiteTown(stored: [.planks: 4])
    let older = town.addSite(.house, x: 4)
    let newer = town.addSite(.house, x: 7)

    town.world.tick()

    #expect(town.delivered(.planks, to: older) == 4)
    #expect(town.delivered(.planks, to: newer) == 0)
}

@Test("several waiting sites share the stores in the order they were placed")
func severalWaitingSitesShareInOrder() {
    var town = SiteTown(stored: [.planks: 6, .wood: 2])
    let first = town.addSite(.house, x: 3)
    let second = town.addSite(.house, x: 5)
    let third = town.addSite(.house, x: 7)
    let watch = town.addSite(.fireWatch, x: 9)

    town.world.tick()

    #expect([first, second, third].map { town.delivered(.planks, to: $0) } == [4, 2, 0])
    #expect(town.delivered(.wood, to: watch) == 2)
}

@Test("a site on an island without stores waits")
func aSiteOnAnIslandWithoutStoresWaits() {
    var town = SiteTown(stored: [.planks: 10], strait: true)
    let house = town.addSite(.house, x: 18)

    for _ in 0 ..< 5 {
        town.world.tick()
    }

    #expect(town.isWaiting(house))
    #expect(town.stored(.planks) == 10)
}

@Test("a burning store gives a waiting site nothing")
func aBurningStoreGivesNothing() {
    var town = SiteTown(stored: [.planks: 10])
    let house = town.addSite(.house, x: 4)
    town.world.buildings[town.center]?.state = .burning

    town.world.tick()

    #expect(town.delivered(.planks, to: house) == 0)
}

@Test("a site demolished while it waits draws nothing more")
func aDemolishedSiteDrawsNothing() {
    var town = SiteTown(stored: [.planks: 1])
    let house = town.addSite(.house, x: 4)
    town.world.tick()
    #expect(town.delivered(.planks, to: house) == 1)

    town.world.enqueue(.demolish(at: TileCoordinate(x: 4, y: 4)))
    town.store(10, of: .planks)
    town.world.tick()

    #expect(town.world.buildings[house] == nil)
    #expect(town.stored(.planks) == 10)
}

@Test("a placement is no longer undoable once its site has drawn goods")
func aDrawEndsTheUndoOffer() throws {
    var town = SiteTown()
    SignatureFixture.inject(.sawmill, at: TileCoordinate(x: 8, y: 4), in: &town.world)
    town.world.enqueue(.beginUndoStep)
    town.world.enqueue(.place(.house, at: TileCoordinate(x: 4, y: 4)))
    town.world.tick()
    let house = try #require(town.world.occupiedTiles[TileCoordinate(x: 4, y: 4)])
    #expect(town.isWaiting(house))
    #expect(town.world.undoOffer != nil)

    town.world.enqueue(.marketBuy(town.center, .planks, 1))
    town.world.tick()

    #expect(town.delivered(.planks, to: house) == 1)
    #expect(town.world.undoOffer == nil)
}

@Test("drawn materials count as used by construction once, when the building is finished")
func drawnMaterialsCountOnce() {
    var town = SiteTown(stored: [.planks: 4])
    let house = town.addSite(.house, x: 4)
    var used: Int {
        town.world.statistics.current.goods[.planks]?.usedByConstruction ?? 0
    }

    town.world.tick()
    #expect(used == 0)

    for _ in 0 ..< BuildingCatalog.spec(for: .house).buildDurationTicks {
        town.world.tick()
    }
    #expect(town.world.buildings[house]?.state == .operational)
    #expect(used == 4)
}

@Test("a site takes nothing from a porter on its way, and comes before the next one")
func aPortersLeftoversGoToTheSiteFirst() {
    var town = SiteTown()
    let home = SignatureFixture.inject(.house, at: TileCoordinate(x: 6, y: 1), in: &town.world)
    var people = HousePopulation()
    people.tier = .citizens
    people.population = 4
    town.world.populations[home] = people
    let site = town.addSite(.house, x: 4)
    // A porter walking back to the town center with planks the house could not take.
    town.world.porters = [Porter(
        id: EntityID(raw: town.world.nextEntityRaw), hub: town.center, house: home,
        path: [TileCoordinate(x: 2, y: 3), TileCoordinate(x: 1, y: 3)],
        basket: [Porter.Load(good: .planks, units: 3)], returning: true
    )]
    town.world.nextEntityRaw &+= 1

    town.world.tick()
    #expect(town.delivered(.planks, to: site) == 0)
    town.world.tick()

    #expect(town.delivered(.planks, to: site) == 3)
    #expect(!town.world.porters.contains { porter in porter.basket.contains { $0.good == .planks } })
}

@Test("a rival's waiting site draws on the rival's island")
func aRivalsSiteDraws() throws {
    var world = World.newGame(layout: .archipelago, seed: 1)
    let rival = try #require(world.rivals.first)
    let center = try #require(world.buildings[rival.townCenterID])
    // A road tile needs no plot, so the site can stand anywhere on the island.
    let anchor = TileCoordinate(x: center.anchor.x, y: center.anchor.y)
    let id = SignatureFixture.inject(.fireWatch, at: anchor, in: &world, state: .constructing, owner: rival.owner)
    world.occupiedTiles[anchor] = rival.townCenterID
    world.buildings[id]?.constructionState = .waitingForMaterials
    _ = world.stockpiles[rival.townCenterID]?.deposit(.wood, amount: 2)

    world.tick()

    #expect(world.buildings[id]?.materialsDelivered[.wood] == 2)
}

/// A sawmill on the town's road, holding `planks` to ship.
private func addSawmill(holding planks: Int, to town: inout SiteTown) {
    let sawmill = SignatureFixture.inject(.sawmill, at: TileCoordinate(x: 9, y: 4), in: &town.world)
    var output = Stockpile(capacity: 16)
    _ = output.deposit(.planks, amount: planks)
    town.world.stockpiles[sawmill] = output
}

@Test("scenario: two sites are not both left half supplied")
func twoSitesAreNotBothLeftHalfSupplied() {
    var town = SiteTown()
    let older = town.addSite(.house, x: 4)
    let newer = town.addSite(.house, x: 7)

    town.store(2, of: .planks)
    town.world.tick()
    #expect([older, newer].map { town.delivered(.planks, to: $0) } == [2, 0])
    town.store(2, of: .planks)
    town.world.tick()
    #expect([older, newer].map { town.delivered(.planks, to: $0) } == [4, 0])
    #expect(!town.isWaiting(older))
    town.store(2, of: .planks)
    town.world.tick()
    #expect([older, newer].map { town.delivered(.planks, to: $0) } == [4, 2])
}

@Test("scenario: a sawmill serves the older site, not the closer one")
func aSawmillServesTheOlderSiteNotTheCloserOne() {
    var town = SiteTown()
    let older = town.addSite(.house, x: 2)
    let closer = town.addSite(.house, x: 6)
    addSawmill(holding: 8, to: &town)

    for _ in 0 ..< 200 {
        town.world.tick()
        if town.delivered(.planks, to: closer) > 0 {
            #expect(town.delivered(.planks, to: older) == 4)
        }
    }

    #expect([older, closer].map { town.delivered(.planks, to: $0) } == [4, 4])
}

@Test("scenario: another good does not hold up the younger site")
func anotherGoodDoesNotHoldUpTheYoungerSite() {
    var town = SiteTown()
    let older = town.addSite(.sawmill, x: 2, delivered: [.planks: 1])
    let younger = town.addSite(.house, x: 6)
    addSawmill(holding: 4, to: &town)

    for _ in 0 ..< 100 {
        town.world.tick()
    }

    #expect(town.delivered(.planks, to: younger) == 4)
    #expect(town.delivered(.planks, to: older) == 1)
    #expect(town.isWaiting(older))
}

@Test("a producer skips an older site its road does not reach")
func aProducerSkipsAnOlderSiteItCannotReach() {
    var town = SiteTown()
    let cutOff = town.addSite(.house, x: 2, y: 7)
    let reachable = town.addSite(.house, x: 6)
    addSawmill(holding: 4, to: &town)

    for _ in 0 ..< 100 {
        town.world.tick()
    }

    #expect([cutOff, reachable].map { town.delivered(.planks, to: $0) } == [0, 4])
}

@Test("a producer leaves a site on another island alone")
func aProducerLeavesAnotherIslandsSiteAlone() {
    var town = SiteTown(strait: true)
    let abroad = town.addSite(.house, x: 18)
    addSawmill(holding: 4, to: &town)

    for _ in 0 ..< 100 {
        town.world.tick()
    }

    #expect(town.delivered(.planks, to: abroad) == 0)
    #expect(town.stored(.planks) == 4)
}

@Test("an older site on the island that still misses the good is served first")
func anOlderSiteIsServedFirst() {
    var town = SiteTown()
    let older = town.addSite(.house, x: 4)
    let younger = town.addSite(.house, x: 7)

    #expect(town.olderSiteWaits(than: younger))
    #expect(!town.olderSiteWaits(than: older))
}

@Test("an older site on another island is not in the way")
func anOlderSiteElsewhereIsNotInTheWay() {
    var town = SiteTown(strait: true)
    town.addSite(.house, x: 18)
    let younger = town.addSite(.house, x: 4)

    #expect(!town.olderSiteWaits(than: younger))
}

@Test("an older site counts only for what no carrier is bringing it", arguments: [(2, true), (3, false)])
func whatIsOnItsWayIsNotMissed(delivered: Int, waits: Bool) {
    var town = SiteTown()
    let older = town.addSite(.house, x: 4, delivered: [.planks: delivered])
    let younger = town.addSite(.house, x: 7)
    town.send(.deliverToConstructionSite(good: .planks, amount: 1, fromProducer: town.center, toBuilding: older))

    #expect(town.olderSiteWaits(than: younger) == waits)
}

@Test("a site on no island waits behind nobody")
func aSiteOnNoIslandWaitsBehindNobody() {
    var town = SiteTown(strait: true)
    town.addSite(.house, x: 14, y: 0)
    let younger = town.addSite(.house, x: 14, y: 6)

    #expect(!town.olderSiteWaits(than: younger))
}

@Test("an island's makers of a good come oldest first")
func makersComeOldestFirst() throws {
    var town = SiteTown(strait: true)
    func build(_ kind: BuildingKind, x: Int) -> EntityID {
        SignatureFixture.inject(kind, at: TileCoordinate(x: x, y: 4), in: &town.world)
    }
    let older = build(.sawmill, x: 4)
    _ = build(.sawmill, x: 18)
    _ = build(.lumberjackHut, x: 10)
    let younger = build(.sawmill, x: 7)

    let map = town.world.tileToIslandMap()
    let home = try #require(town.world.buildings[older].flatMap { town.world.islandFor(building: $0, tileToIsland: map) })

    #expect(town.world.producers(of: .planks, onIsland: home, tileToIsland: map).map(\.id) == [older, younger])
}
