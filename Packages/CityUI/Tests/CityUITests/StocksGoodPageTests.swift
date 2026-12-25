import Foundation
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// Spec: `platform-shells` / A good's page in the stocks panel, The page says who used the good,
// The page names waiting building sites.

private let house = TileCoordinate(x: 4, y: 4)

/// Grass with a town center, its islands named and the camera on it. `strait` cuts the map in two.
private func town(strait: Int? = nil) -> World {
    var world = World.fixtureWithTerrain(width: 24, height: 12, fill: .grass, seed: 1)
    if let strait {
        for y in 0 ..< world.mapHeight {
            world.terrainGrid[y * world.mapWidth + strait] = .water
        }
    }
    placeOperational(.townCenter, at: TileCoordinate(x: 0, y: 0), in: &world)
    return lookingNamed(world, at: house)
}

private func flow(_ set: (inout GoodFlow) -> Void) -> GoodFlow {
    var flow = GoodFlow()
    set(&flow)
    return flow
}

/// The running season, after `last` as the season before it.
private func record(_ world: inout World, _ good: Good, this: GoodFlow, last: GoodFlow? = nil) {
    world.statistics.current.goods[good] = this
    if let last {
        var season = SeasonStatistics()
        season.goods[good] = last
        world.statistics.seasons = [season]
    }
}

@discardableResult
private func waitingHouse(at anchor: TileCoordinate, owner: Owner = .player, delivered: Int = 0, in world: inout World) -> EntityID {
    let id = EntityID(raw: world.nextEntityRaw)
    world.nextEntityRaw &+= 1
    world.buildings[id] = Building(
        id: id, kind: .house, anchor: anchor, state: .constructing, constructionState: .waitingForMaterials,
        materialsDelivered: delivered > 0 ? [.planks: delivered] : [:], owner: owner
    )
    return id
}

private func page(_ good: Good, in world: World) -> StocksGoodPage {
    let snapshot = world.snapshot()
    return StocksGoodPage(good: good, snapshot: snapshot, island: snapshot.island(at: house))
}

private func rows(_ page: StocksGoodPage) -> [String] {
    page.sections.flatMap(\.rows).map { "\($0.label) \($0.figures.map(String.init).joined(separator: " "))" }
}

@MainActor
private func session(_ world: World) -> GameSession {
    let session = GameSession(world: world)
    session.showsPhonePanels = true
    session.step()
    session.toggleStocks()
    return session
}

@Test("scenario: a tap opens the page")
@MainActor
func tapOpensThePage() {
    let session = session(town())
    session.hud.showsAllGoods = true
    session.hud.openStocksPage(.planks)
    #expect(session.stocksGoodPage?.good == .planks)
    session.hud.closeStocksPage()
    #expect(session.stocksGoodPage == nil)
    #expect(session.hud.isStocksTrayOpen)
    #expect(session.hud.showsAllGoods, "Back returns to the list as it was")
}

@Test("scenario: closing forgets the page")
@MainActor
func closingForgetsThePage() {
    let session = session(town())
    session.hud.openStocksPage(.planks)
    session.toggleStocks()
    session.toggleStocks()
    #expect(session.hud.isStocksTrayOpen)
    #expect(session.stocksGoodPage == nil)
}

@Test("scenario: houses used the planks")
func housesUsedThePlanks() {
    var world = town()
    record(&world, .planks, this: flow { $0.usedByHouses = 17 }, last: flow { $0.usedByHouses = 16 })
    let page = page(.planks, in: world)
    #expect(page.columns == ["This season", "Last season"])
    #expect(page.sections.map(\.title) == ["Used by"])
    #expect(rows(page) == ["Houses 17 16"])
}

@Test("scenario: the sawmill used the wood")
func sawmillUsedTheWood() {
    var world = town()
    record(&world, .wood, this: flow { $0.usedByProduction = 40 })
    #expect(rows(page(.wood, in: world)) == ["Workshops 40"])
}

@Test("scenario: the first season")
func theFirstSeason() {
    var world = town()
    record(&world, .planks, this: flow { $0.made = 3 })
    #expect(page(.planks, in: world).columns == ["This season"])
}

@Test("scenario: nothing happened yet")
func nothingHappenedYet() {
    var world = town()
    // Used three seasons ago, and not since.
    var used = SeasonStatistics()
    used.goods[.wine] = flow { $0.usedByHouses = 2 }
    world.statistics.seasons = [used, SeasonStatistics(), SeasonStatistics()]
    let page = page(.wine, in: world)
    #expect(page.sections.isEmpty)
    #expect(page.waiting == nil)
    // The line names the two seasons it covers: the good may have moved before them.
    #expect(GameText.string("stocks.good.none", in: .en) == "Nothing came in or went out this season or last")
    #expect(GameText.string("stocks.good.none", in: .de) == "Diese und letzte Jahreszeit ohne Zugang und Abgang")
}

@Test("every flow has its row, grouped as came in, used by and sold")
func everyFlowHasItsRow() {
    var world = town()
    record(&world, .planks, this: flow {
        $0.made = 1
        $0.bought = 2
        $0.usedByHouses = 3
        $0.usedByProduction = 4
        $0.usedByConstruction = 5
        $0.sold = 6
    })
    let page = page(.planks, in: world)
    #expect(page.sections.map(\.title) == ["Came in", "Used by", nil])
    #expect(rows(page) == ["Made 1", "Bought 2", "Houses 3", "Workshops 4", "Building sites 5", "Sold 6"])
}

@Test("scenario: one house waits for planks")
func oneHouseWaitsForPlanks() {
    var world = town()
    waitingHouse(at: house, in: &world)
    #expect(page(.planks, in: world).waiting?.text == "1 building site waits for 4 planks")
    #expect(page(.wood, in: world).waiting == nil)
}

@Test("waiting sites count what is still missing, and a rival's or another island's does not count")
func waitingSitesAreThePlayersHere() {
    var world = town(strait: 14)
    waitingHouse(at: house, delivered: 1, in: &world)
    waitingHouse(at: TileCoordinate(x: 8, y: 4), in: &world)
    waitingHouse(at: TileCoordinate(x: 4, y: 8), owner: .rival(1), in: &world)
    waitingHouse(at: TileCoordinate(x: 18, y: 4), in: &world)
    #expect(page(.planks, in: world).waiting?.text == "2 building sites wait for 7 planks")
}

@Test("the page says that its figures count every island, once the player has two")
func countsAllIslands() {
    var world = town(strait: 14)
    #expect(!page(.planks, in: world).countsAllIslands)
    placeOperational(.house, at: TileCoordinate(x: 18, y: 4), owner: .rival(1), in: &world)
    #expect(!page(.planks, in: world).countsAllIslands)
    placeOperational(.house, at: TileCoordinate(x: 20, y: 4), in: &world)
    #expect(page(.planks, in: world).countsAllIslands)
}

#if canImport(AppKit)
private extension StocksPageMetrics {
    /// The iPhone's sizes at its default text setting: the Mac's text styles are smaller.
    static let phone = StocksPageMetrics(
        column: .system(size: 12, weight: .semibold),
        row: .system(size: 13),
        figure: .system(size: 13, weight: .semibold, design: .monospaced),
        note: .system(size: 13, weight: .semibold)
    )
}

@Test("in German, at 375 points, no line of the page needs more room than it has")
@MainActor
func germanPageFits() {
    Language.$scoped.withValue(.de) {
        var world = town(strait: 14)
        placeOperational(.house, at: TileCoordinate(x: 18, y: 4), in: &world)
        for _ in 0 ..< 12 {
            waitingHouse(at: house, in: &world)
        }
        let all = flow {
            $0.made = 888
            $0.bought = 888
            $0.usedByHouses = 888
            $0.usedByProduction = 888
            $0.usedByConstruction = 888
            $0.sold = 888
        }
        record(&world, .planks, this: all, last: all)
        let view = StocksGoodPageBody(page: page(.planks, in: world), metrics: .phone)
        let empty = StocksGoodPageBody(page: page(.wine, in: world), metrics: .phone)
        for body in [view, empty] {
            let width = NSHostingView(rootView: body.fixedSize()).fittingSize.width
            #expect(width <= 375 - 2 * StocksPanelView.margin, "\(width)")
        }
    }
}
#endif
