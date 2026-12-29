import Foundation
import Testing
@testable import CityCore

// Scenarios of openspec/changes/add-decorations: decorations and forestry.

/// Open grass with a town center's money, all of it the player's.
private func meadow(money: Int64 = 2000) -> World {
    var world = World.fixtureWithTerrain(width: 20, height: 20, fill: .grass, seed: 1)
    world.economy.balance = money
    return world
}

private func spot(_ x: Int, _ y: Int) -> TileCoordinate {
    TileCoordinate(x: x, y: y)
}

private func row(_ count: Int, y: Int = 10) -> [TileCoordinate] {
    (0 ..< count).map { spot(2 + $0, y) }
}

private extension World {
    mutating func send(_ command: Command) {
        enqueue(command)
        _ = tick()
    }

    /// A player command inside an undo step, as the shell sends it.
    mutating func step(_ command: Command) {
        enqueue(.beginUndoStep)
        send(command)
    }

    mutating func undo() {
        guard let offer = undoOffer else { return }
        send(.undoPlacement(step: offer.step))
    }

    func count(_ kind: DecorationKind) -> Int {
        decorations?.anchors(of: kind).count ?? 0
    }

    func value() -> Int64 {
        DecorationKind.allCases.reduce(0) { $0 + Int64(count($1)) * $1.price }
    }
}

// MARK: - The pieces and where they stand

@Test("scenario: prices and sizes")
func scenarioPricesAndSizes() {
    #expect(DecorationKind.allCases.map(\.price) == [10, 25, 15, 20, 30, 20, 600, 400])
    for kind in DecorationKind.allCases {
        #expect(kind.footprint == (kind == .fountain ? Footprint(width: 2, height: 2) : .single), "\(kind)")
    }
}

@Test("scenario: from the first minute")
func scenarioFromTheFirstMinute() throws {
    var world = World.newGame(layout: .singleIsland, seed: 0, difficulty: .hard)
    let money = world.economy.balance
    let free = try #require((0 ..< world.mapHeight).lazy.flatMap { y in
        (0 ..< world.mapWidth).map { spot($0, y) }
    }.first { world.decorationRejection(.statue, at: $0) == nil })
    world.send(.decorate(.statue, at: [free]))
    #expect(world.count(.statue) == 1)
    #expect(world.economy.balance == money - 600)
}

@Test("scenario: refused ground")
func scenarioRefusedGround() {
    var world = meadow()
    world.terrainGrid[0] = .water
    world.terrainGrid[1] = .mountain
    world.send(.place(.road, at: spot(2, 0)))
    let money = world.economy.balance
    #expect(world.decorationRejection(.hedge, at: spot(0, 0)) == .site(.terrainNotBuildable))
    #expect(world.decorationRejection(.hedge, at: spot(1, 0)) == .site(.rockKeptForMines))
    #expect(world.decorationRejection(.hedge, at: spot(2, 0)) == .site(.tileOccupied))
    #expect(world.decorationRejection(.hedge, at: spot(-1, 0)) == .site(.outOfBounds))
    #expect(world.decorationRejection(.fountain, at: spot(19, 19)) == .site(.outOfBounds))
    world.send(.decorate(.hedge, at: [spot(0, 0), spot(1, 0), spot(2, 0), spot(-1, 0)]))
    #expect(world.decorations == nil)
    #expect(world.economy.balance == money)
}

@Test("a piece on a rival's island, or on one nobody lives on, is refused like a building")
func piecesStayOnThePlayersIslands() throws {
    var world = islandGame(islandsToSettle: true)
    let map = world.tileToIslandMap()
    let rival = try #require(world.rivals.first)
    let empty = try #require(world.islandsToSettle.first)
    func grass(on island: IslandID) throws -> TileCoordinate {
        try #require(map.filter { $0.value == island && world.terrain(at: $0.key) == .grass && !world.isTaken($0.key) }
            .keys.min { ($0.y, $0.x) < ($1.y, $1.x) })
    }
    let theirs = try grass(on: rival.islandID), nobodys = try grass(on: empty.islandID)
    #expect(world.decorationRejection(.hedge, at: theirs) == .site(.foreignIsland(rival.owner)))
    #expect(world.decorationRejection(.hedge, at: nobodys) == .site(.nobodyLives(on: empty.islandID)))
    let money = world.economy.balance
    world.send(.decorate(.hedge, at: [theirs, nobodys]))
    #expect(world.decorations == nil)
    #expect(world.economy.balance == money)
}

@Test("scenario: a lamp on paving, and paving under a bench")
func scenarioALampOnPaving() {
    var world = meadow()
    world.send(.decorate(.paving, at: [spot(2, 2)]))
    world.send(.decorate(.lamp, at: [spot(2, 2)]))
    world.send(.decorate(.bench, at: [spot(3, 2)]))
    world.send(.decorate(.paving, at: [spot(3, 2)]))
    for tile in [spot(2, 2), spot(3, 2)] {
        #expect(world.decorations?.paving(at: tile) != nil)
        #expect(world.decorations?.piece(at: tile) != nil)
    }
    #expect(world.decorationRejection(.paving, at: spot(2, 2)) == .site(.tileOccupied))
    #expect(world.decorationRejection(.bench, at: spot(2, 2)) == .site(.tileOccupied))
}

@Test("scenario: a tree needs soil")
func scenarioATreeNeedsSoil() {
    var world = meadow()
    world.send(.decorate(.paving, at: [spot(2, 2)]))
    for kind in [DecorationKind.tree, .hedge, .flowerBed] {
        #expect(world.decorationRejection(kind, at: spot(2, 2)) == .needsSoil, "\(kind)")
    }
    world.send(.decorate(.tree, at: [spot(3, 2)]))
    #expect(world.decorationRejection(.paving, at: spot(3, 2)) == .site(.tileOccupied))
}

@Test("scenario: a house does not replace a garden")
func scenarioAHouseDoesNotReplaceAGarden() {
    var world = meadow()
    world.send(.decorate(.flowerBed, at: [spot(5, 5)]))
    #expect(world.canPlace(.house, at: spot(4, 4)) == .rejected(.tileOccupied))
    #expect(world.canPlace(.road, at: spot(5, 5)) == .rejected(.tileOccupied))
    world.send(.place(.house, at: spot(4, 4)))
    #expect(world.buildings.isEmpty)
    #expect(world.count(.flowerBed) == 1)
}

@Test("scenario: the wood comes back")
func scenarioTheWoodComesBack() {
    var world = meadow()
    world.terrainGrid[0] = .forest
    world.send(.decorate(.bench, at: [spot(0, 0)]))
    world.send(.harvestForest(at: spot(0, 0)))
    world.send(.clearDecorations(at: [spot(0, 0)], all: false))
    #expect(world.terrain(at: spot(0, 0)) == .forest)
    #expect(!world.isTaken(spot(0, 0)))
}

// MARK: - Rows, paving and removing

@Test("scenario: a row with a gap")
func scenarioARowWithAGap() {
    var world = meadow()
    world.send(.place(.house, at: spot(4, 9)))
    let money = world.economy.balance
    world.send(.decorate(.tree, at: [spot(2, 10), spot(3, 10), spot(4, 10), spot(6, 10), spot(7, 10), spot(8, 10)]))
    #expect(world.count(.tree) == 5)
    #expect(world.economy.balance == money - 125)
}

@Test("scenario: the money ends the row")
func scenarioTheMoneyEndsTheRow() {
    var world = meadow(money: 110)
    world.send(.decorate(.tree, at: row(6)))
    #expect(world.decorations?.anchors(of: .tree) == row(4))
    #expect(world.economy.balance == 10)
}

@Test("scenario: paving does not join the road graph")
func scenarioPavingIsNoRoad() {
    var world = meadow()
    world.send(.place(.road, at: spot(2, 2)))
    world.send(.decorate(.paving, at: [spot(3, 2), spot(4, 2)]))
    #expect(world.roadGraph.roadTiles == [spot(2, 2)])
}

@Test("scenario: six trees removed")
func scenarioSixTrees() {
    var world = meadow()
    world.send(.decorate(.tree, at: row(6)))
    let money = world.economy.balance
    world.send(.clearDecorations(at: row(6), all: true))
    #expect(world.economy.balance == money + 150)
    #expect(world.decorations == nil)
    #expect(row(6).allSatisfy { !world.isTaken($0) })
}

@Test("scenario: first the lamp, then the paving")
func scenarioFirstTheLampThenThePaving() {
    var world = meadow()
    world.send(.decorate(.paving, at: [spot(2, 2)]))
    world.send(.decorate(.lamp, at: [spot(2, 2)]))
    var money = world.economy.balance
    world.send(.clearDecorations(at: [spot(2, 2)], all: false))
    #expect(world.economy.balance == money + 30)
    #expect(world.count(.paving) == 1)
    money = world.economy.balance
    world.send(.clearDecorations(at: [spot(2, 2)], all: false))
    #expect(world.economy.balance == money + 10)
    #expect(world.decorations == nil)
}

@Test("any tile of a fountain means the fountain, and takes it once")
func anyTileOfAFountainMeansTheFountain() {
    var world = meadow()
    let tiles = DecorationKind.fountain.footprint.tiles(anchor: spot(4, 4))
    world.send(.decorate(.paving, at: tiles))
    world.send(.decorate(.fountain, at: [spot(4, 4)]))
    let money = world.economy.balance
    world.send(.clearDecorations(at: tiles.reversed(), all: false))
    #expect(world.economy.balance == money + 400)
    #expect(world.count(.paving) == 4)
    world.send(.decorate(.fountain, at: [spot(4, 4)]))
    world.send(.clearDecorations(at: [spot(5, 5)], all: true))
    #expect(world.count(.fountain) == 0)
    #expect(world.count(.paving) == 3)
}

@Test("demolishing a building still pays half")
func demolishingStillPaysHalf() {
    var world = meadow()
    world.send(.place(.house, at: spot(4, 4)))
    let money = world.economy.balance
    world.send(.demolish(at: spot(4, 4)))
    #expect(world.economy.balance == money + 25)
}

@Test("scenario: no money from nothing", arguments: [1, 2, 3] as [UInt64])
func scenarioNoMoneyFromNothing(seed: UInt64) {
    var world = meadow(money: 3000)
    var random = DeterministicRNG(seed: seed)
    func roll(_ bound: Int) -> Int {
        Int(random.next() % UInt64(bound))
    }
    var undone = 0
    for _ in 0 ..< 200 {
        let tiles = (0 ... roll(4)).map { _ in spot(roll(8), roll(8)) }
        switch roll(4) {
        case 0: world.step(.decorate(DecorationKind.allCases[roll(8)], at: tiles))
        case 1: world.send(.decorate(DecorationKind.allCases[roll(8)], at: tiles))
        case 2: world.send(.clearDecorations(at: tiles, all: roll(2) == 0))
        default:
            undone += world.undoOffer == nil ? 0 : 1
            world.undo()
        }
        #expect(world.economy.balance == 3000 - world.value())
    }
    #expect(undone > 0)
}

// MARK: - Undo

@Test("scenario: one undo for the avenue")
func scenarioOneUndoForTheAvenue() {
    var world = meadow()
    world.step(.decorate(.tree, at: row(12)))
    #expect(world.undoOffer?.refund == 300)
    world.undo()
    #expect(world.decorations == nil)
    #expect(world.economy.balance == 2000)
}

@Test("scenario: paving stays under an undone lamp")
func scenarioPavingStaysUnderAnUndoneLamp() {
    var world = meadow()
    world.send(.decorate(.paving, at: [spot(2, 2)]))
    world.step(.decorate(.lamp, at: [spot(2, 2)]))
    world.undo()
    #expect(world.count(.lamp) == 0)
    #expect(world.count(.paving) == 1)
}

@Test("scenario: removing ends the offer", arguments: ["remove", "placement", "demolish", "window", "second row"])
func scenarioTheOfferEnds(by: String) {
    var world = meadow()
    world.send(.place(.road, at: spot(0, 0)))
    world.step(.decorate(.tree, at: row(3)))
    #expect(world.undoOffer != nil)
    switch by {
    case "remove": world.send(.clearDecorations(at: [spot(2, 10)], all: false))
    case "placement": world.send(.place(.road, at: spot(1, 0)))
    case "demolish": world.send(.demolish(at: spot(0, 0)))
    case "second row": world.send(.decorate(.hedge, at: [spot(2, 2)]))
    default:
        for _ in 0 ..< UndoOffer.windowTicks {
            _ = world.tick()
        }
    }
    #expect(world.undoOffer == nil)
}

@Test("a step holds one command's pieces")
func aStepHoldsOneCommandsPieces() {
    var world = meadow()
    world.enqueue(.beginUndoStep)
    world.enqueue(.decorate(.tree, at: [spot(2, 2)]))
    world.send(.decorate(.tree, at: [spot(3, 2)]))
    #expect(world.undoOffer == nil)
}

@Test("an offer with a piece gone does nothing")
func anOfferWithAPieceGoneDoesNothing() {
    var world = meadow()
    world.step(.decorate(.tree, at: row(3)))
    world.decorations?.remove(DecorationLayer.Piece(kind: .tree, anchor: spot(3, 10)))
    let money = world.economy.balance
    world.undo()
    #expect(world.undoOffer == nil)
    #expect(world.count(.tree) == 2)
    #expect(world.economy.balance == money)
}

@Test("a queued undo of a row is done for the save")
func aQueuedUndoOfARowIsDoneForTheSave() throws {
    var world = meadow()
    world.step(.decorate(.tree, at: row(3)))
    try world.enqueue(.undoPlacement(step: #require(world.undoOffer).step))
    let settled = world.settledForSave()
    #expect(settled.decorations == nil)
    #expect(settled.economy.balance == 2000)
}

// MARK: - What leaves them alone

@Test("scenario: an hour with rivals")
func scenarioAnHourWithRivals() {
    var world = World.newGame(layout: .archipelago, seed: 42, difficulty: .hard)
    for _ in 0 ..< 3000 {
        _ = world.tick()
    }
    #expect(world.decorations == nil)
}

// MARK: - A street the family loves

@Test("scenario: three kinds")
func scenarioThreeKinds() throws {
    var world = meadow()
    world.send(.place(.house, at: spot(8, 8)))
    let house = try #require(world.buildings.keys.first)
    #expect(!world.lovesItsStreet(house))
    world.send(.decorate(.tree, at: [spot(5, 8), spot(12, 8)]))
    world.send(.decorate(.bench, at: [spot(8, 5)]))
    #expect(!world.lovesItsStreet(house))
    world.send(.decorate(.lamp, at: [spot(13, 8)]))
    #expect(!world.lovesItsStreet(house), "4 tiles away")
    world.send(.decorate(.paving, at: [spot(9, 12)]))
    #expect(world.lovesItsStreet(house))
}

@Test("scenario: only words")
func scenarioOnlyWords() {
    var plain = World.chainFixture()
    var pretty = plain
    pretty.economy.credit(5000)
    plain.economy.credit(5000)
    let houses = pretty.buildings.values.filter { $0.kind == .house }
    let tiles = houses.flatMap { house in
        (-3 ... 4).map { spot(house.anchor.x + $0, house.anchor.y - 2) }
    }
    pretty.send(.decorate(.flowerBed, at: tiles))
    _ = plain.tick()
    for _ in 0 ..< 6000 {
        _ = plain.tick()
        _ = pretty.tick()
    }
    #expect(plain.economy.balance - pretty.economy.balance == pretty.value())
    #expect(plain.populations == pretty.populations)
    #expect(plain.stockpiles == pretty.stockpiles)
}

// MARK: - Forestry and roads

@Test("scenario: the avenue stays")
func scenarioTheAvenueStays() {
    var world = meadow()
    world.send(.place(.lumberjackHut, at: spot(8, 8)))
    let trees = [spot(7, 7), spot(10, 7), spot(7, 10), spot(10, 10)]
    world.send(.decorate(.tree, at: trees))
    for _ in 0 ..< 1000 {
        _ = world.tick()
    }
    #expect(world.count(.tree) == 4)
    #expect(world.catchmentCount(kind: .lumberjackHut, anchor: spot(8, 8), owner: .player) == 0)
    #expect(world.stockpiles.values.allSatisfy { $0.quantity(of: .wood) == 0 })
}

@Test("scenario: a forester works around a garden")
func scenarioAForesterWorksAroundAGarden() {
    var world = meadow(money: 20000)
    world.send(.place(.forester, at: spot(8, 8)))
    let before = world.catchmentCount(kind: .forester, anchor: spot(8, 8), owner: .player)
    let open = spot(7, 7)
    let all = (0 ..< 20).flatMap { y in (0 ..< 20).map { spot($0, y) } }
    world.send(.decorate(.flowerBed, at: all.filter { $0 != open }))
    #expect(before > 1)
    #expect(world.catchmentCount(kind: .forester, anchor: spot(8, 8), owner: .player) == 1)
    for _ in 0 ..< 1000 {
        _ = world.tick()
    }
    #expect(all.filter { world.terrain(at: $0) == .forest } == [open])
}

@Test("a road offer goes around a piece")
func aRoadOfferGoesAroundAPiece() throws {
    var world = meadow()
    let ring = (0 ..< 20).map { spot(5, $0) }
    world.send(.decorate(.hedge, at: ring))
    let map = world.tileToIslandMap()
    let island = try #require(map[spot(0, 0)])
    let steps = world.roadSteps(fromRingOf: spot(2, 2), island: island, tileToIsland: map)
    #expect(steps[spot(4, 2)] != nil)
    #expect(ring.allSatisfy { steps[$0] == nil })
    #expect(steps[spot(10, 2)] == nil)
}

@Test("the layer is saved in row order, a few bytes a piece")
func theLayerIsSavedSmall() throws {
    var world = World.fixtureWithTerrain(width: 40, height: 40, fill: .grass, seed: 1)
    world.economy.balance = 100_000
    let empty = try JSONEncoder().encode(world).count
    let tiles = (0 ..< 25).flatMap { y in (0 ..< 20).map { spot(19 - $0, 39 - y) } }
    world.send(.decorate(.flowerBed, at: tiles))
    #expect(world.count(.flowerBed) == 500)
    #expect(world.decorations?.anchors(of: .flowerBed) == tiles.sorted { ($0.y, $0.x) < ($1.y, $1.x) })
    #expect(try JSONEncoder().encode(world).count - empty < 10000)
}

@Test("a piece on a felled tile ends its regrowth as a building does")
func aPieceOnAFelledTileEndsItsRegrowth() throws {
    var world = islandGame(islandsToSettle: true)
    let map = world.tileToIslandMap()
    let island = try #require(world.islandsToSettle.first).islandID
    let tile = try #require(map.filter { $0.value == island && world.terrain(at: $0.key) == .forest }
        .keys.min { ($0.y, $0.x) < ($1.y, $1.x) })
    world.terrainGrid[tile.y * world.mapWidth + tile.x] = .grass
    world.startRegrowth(at: tile)
    #expect(world.islandGame?.regrowing?.map(\.tile) == [tile])
    // Nobody may place on the island until it is settled.
    let index = try #require(world.islandsToSettle.firstIndex { $0.islandID == island })
    world.islandGame?.islandsToSettle?[index].isSettled = true
    world.economy.balance = 100
    world.send(.decorate(.hedge, at: [tile]))
    #expect(world.count(.hedge) == 1)
    #expect(world.islandGame?.regrowing?.isEmpty == true)
    world.send(.clearDecorations(at: [tile], all: false))
    for _ in 0 ..< IslandStartCatalog.oldForestRegrowTicks {
        _ = world.tick()
    }
    #expect(world.terrain(at: tile) == .grass)
}

@Test("the layer reads back what it writes, and nothing else")
func theLayerReadsBackWhatItWrites() throws {
    var world = meadow()
    world.send(.decorate(.paving, at: [spot(2, 2)]))
    world.send(.decorate(.lamp, at: [spot(2, 2)]))
    world.send(.decorate(.fountain, at: [spot(5, 5)]))
    let layer = try #require(world.decorations)
    let data = try JSONEncoder().encode(layer)
    #expect(try JSONDecoder().decode(DecorationLayer.self, from: data) == layer)
    #expect(layer.coveredTiles.count == 5)
    for bad in [#"{"gnome":[1,1]}"#, #"{"tree":[1]}"#] {
        #expect(throws: DecodingError.self) { try JSONDecoder().decode(DecorationLayer.self, from: Data(bad.utf8)) }
    }
}

/// Design D2: a rule that looks in `occupiedTiles` alone would not see a piece.
@Test("no rule asks occupiedTiles for a free tile but isTaken")
func noRuleAsksOccupiedTilesForAFreeTile() throws {
    let sources = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Sources/CityCore")
    let emptiness = /occupiedTiles\[[^\]]*\]\s*[!=]=\s*nil/
    var asking: [String] = []
    let files = try #require(FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil))
    for case let file as URL in files {
        guard file.pathExtension == "swift", file.lastPathComponent != "World+Decorations.swift" else { continue }
        let text = try String(contentsOf: file, encoding: .utf8)
        if text.firstMatch(of: emptiness) != nil { asking.append(file.lastPathComponent) }
    }
    #expect(asking == [])
}

@Test("a snapshot carries the pieces, and tells the paved tiles")
func aSnapshotCarriesThePieces() {
    var world = meadow()
    #expect(world.snapshot().decorations == nil)
    world.send(.decorate(.paving, at: [spot(3, 3), spot(4, 3)]))
    world.send(.decorate(.lamp, at: [spot(3, 3)]))
    let layer = world.snapshot().decorations
    #expect(layer == world.decorations)
    #expect(layer?.pavedTiles == [spot(3, 3), spot(4, 3)])
}
