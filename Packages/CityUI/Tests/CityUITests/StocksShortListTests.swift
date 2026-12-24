import Foundation
import Testing
@testable import CityCore
@testable import CityUI

// Spec: `platform-shells` / The stocks panel shows what matters first.

private let house = TileCoordinate(x: 4, y: 4)

/// `world` with its islands named, as the HUD shows only a named one, and the camera on the house.
private func lookingAtTheHouse(_ world: World) -> World {
    var world = world
    world.islands = IslandDetector.detectIslands(
        width: world.mapWidth, height: world.mapHeight, terrain: world.terrainGrid,
        mapHeightForClimate: world.mapHeight, seed: world.seed
    )
    world.camera = Camera(centerX: Double(house.x), centerY: Double(house.y), zoom: 1)
    return world
}

/// The HUD as it reads `world` with the iPhone's panel open.
private func hud(_ world: World) -> HUDViewModel {
    let snapshot = lookingAtTheHouse(world).snapshot()
    let hud = HUDViewModel()
    hud.apply(snapshot)
    hud.noteGoodsInUse(snapshot)
    return hud
}

private func chip(_ good: Good, in chips: [HUDGoodChip]) -> HUDGoodChip? {
    chips.first { $0.good == good }
}

@Test("scenario: a needed good that ran out is marked")
func neededGoodThatRanOutIsMarked() {
    var (world, _) = marketStrip()
    placeOperational(.house, at: house, residents: 4, in: &world)
    #expect(chip(.food, in: hud(world).stocksShortList) == HUDGoodChip(good: .food, count: 0, isShort: true))
}

@Test("scenario: an unneeded good stays out")
func unneededGoodStaysOut() {
    var (world, _) = marketStrip()
    placeOperational(.house, at: house, residents: 4, in: &world)
    let hud = hud(world)
    #expect(chip(.wine, in: hud.stocksShortList) == nil)
    #expect(chip(.wine, in: hud.stocksRow) == HUDGoodChip(good: .wine, count: 0))
}

@Test("a good the island holds is listed, and is not short")
func heldGoodIsListed() {
    var (world, hub) = marketStrip()
    _ = world.stockpiles[hub]?.deposit(.wine, amount: 3)
    placeOperational(.house, at: house, residents: 4, in: &world)
    #expect(chip(.wine, in: hud(world).stocksShortList) == HUDGoodChip(good: .wine, count: 3))
}

@Test("an input of the player's buildings is listed, a rival's is not")
func inputsOfPlayerBuildings() {
    var (world, _) = marketStrip()
    placeOperational(.bakery, at: house, in: &world)
    placeOperational(.weaver, at: TileCoordinate(x: 10, y: 4), owner: .rival(1), in: &world)
    let short = hud(world).stocksShortList
    #expect(chip(.flour, in: short) == HUDGoodChip(good: .flour, count: 0, isShort: true))
    #expect(chip(.wool, in: short) == nil)
}

@Test("a needed good that nothing stores is listed in the iPhone's panel alone")
func unstorableNeedStaysOffTheTray() {
    var world = World.fixtureWithTerrain(width: 24, height: 24, fill: .grass, seed: 1)
    placeOperational(.house, at: house, residents: 4, in: &world)
    let hud = hud(world)
    #expect(chip(.food, in: hud.stocksRow) == nil)
    #expect(chip(.food, in: hud.stocksPanelRow) == HUDGoodChip(good: .food, count: 0, isShort: true))
    #expect(chip(.food, in: hud.stocksShortList) != nil)
}

@Test("only the open iPhone panel looks for the goods in use")
@MainActor
func onlyTheOpenPanelLooksForTheGoodsInUse() {
    var (world, _) = marketStrip()
    placeOperational(.house, at: house, residents: 4, in: &world)
    let session = GameSession(world: lookingAtTheHouse(world))
    session.showsPhonePanels = true
    session.step()
    #expect(session.hud.goodsInUse.isEmpty)
    session.toggleStocks()
    #expect(session.hud.goodsInUse.contains(.food), "the first frame is right")
    session.step()
    #expect(session.hud.goodsInUse.contains(.food))
    session.toggleStocks()
    session.step()
    #expect(session.hud.goodsInUse.isEmpty)

    let pad = GameSession(world: lookingAtTheHouse(world))
    pad.showsPhonePanels = false
    pad.toggleStocks()
    pad.step()
    #expect(pad.hud.goodsInUse.isEmpty)
}

@Test("scenario: no stocks for a rival")
@MainActor
func noStocksForARival() {
    let session = GameSession(world: World.newGame(layout: .archipelago, seed: 0))
    session.showsPhonePanels = true
    session.toggleStocks()
    session.hud.currentIslandRival = "Ostmark"
    session.closeRivalStocks()
    #expect(!session.hud.isStocksTrayOpen)
    #expect(session.isThumbBarItemDisabled(.stocks))
    #expect(!session.isThumbBarItemDisabled(.build))
}

@Test("closing the stocks brings the short list back")
func closingTheStocksBringsTheShortListBack() {
    let hud = HUDViewModel()
    hud.toggleStocksTray()
    hud.showsAllGoods = true
    hud.toggleStocksTray()
    #expect(!hud.showsAllGoods)
}

// MARK: - The corner minimap yields on iPhone

@MainActor
@Test("scenario: the minimap returns")
func theMinimapYieldsToTheStocksBesideTheRail() {
    let landscape = HUDLayout.make(size: CGSize(width: 874, height: 402), idiom: .phone)
    #expect(CityRootView.minimapYields(to: .stocks, layout: landscape))
    #expect(!CityRootView.minimapYields(to: .none, layout: landscape), "it comes back")
    let portrait = HUDLayout.make(size: CGSize(width: 402, height: 874), idiom: .phone)
    #expect(!CityRootView.minimapYields(to: .stocks, layout: portrait), "the corner is at the top")
    let pad = HUDLayout.make(size: CGSize(width: 1180, height: 820), idiom: .pad)
    #expect(!CityRootView.minimapYields(to: .stocks, layout: pad))
}
