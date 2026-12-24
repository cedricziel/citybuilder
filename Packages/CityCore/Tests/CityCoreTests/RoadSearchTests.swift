import Foundation
import Testing
@testable import CityCore

// road-network / Pathfinding cache invalidation: what a search over the
// roads found is kept until a road changes, and never changes a game.

private func tile(_ x: Int, _ y: Int) -> TileCoordinate {
    TileCoordinate(x: x, y: y)
}

/// A straight road from (0, 0) to (6, 0), and a detour over y = 1.
private func ladder() -> RoadGraph {
    var graph = RoadGraph()
    for x in 0 ... 6 {
        graph.addRoad(at: tile(x, 0))
    }
    for x in 2 ... 4 {
        graph.addRoad(at: tile(x, 1))
    }
    return graph
}

@Test("scenario: cache invalidated on road change")
func scenarioCacheInvalidatedOnRoadChange() {
    var graph = ladder()
    #expect(graph.shortestPath(from: tile(0, 0), to: tile(6, 0))?.count == 7)
    #expect(graph.reach(from: [tile(0, 0)], upTo: 9)[tile(6, 0)] == 6)

    graph.removeRoad(at: tile(3, 0))
    #expect(graph.shortestPath(from: tile(0, 0), to: tile(6, 0))?.count == 9)
    #expect(graph.reach(from: [tile(0, 0)], upTo: 9)[tile(6, 0)] == 8)

    // The missing path is kept as well, and forgotten once a road joins the ends.
    graph.removeRoad(at: tile(3, 1))
    #expect(graph.shortestPath(from: tile(0, 0), to: tile(6, 0)) == nil)
    #expect(graph.reach(from: [tile(0, 0)], upTo: 9)[tile(6, 0)] == nil)
    #expect(graph.componentLabels()[tile(0, 0)] != graph.componentLabels()[tile(6, 0)])

    graph.addRoad(at: tile(3, 0))
    #expect(graph.shortestPath(from: tile(0, 0), to: tile(6, 0))?.count == 7)
    #expect(graph.componentLabels()[tile(0, 0)] == graph.componentLabels()[tile(6, 0)])
}

@Test("the same search runs once while the roads stay as they are")
func theSameSearchRunsOnceWhileTheRoadsStayAsTheyAre() {
    var graph = ladder()
    graph.addRoad(at: tile(20, 20))
    for _ in 0 ..< 3 {
        #expect(graph.shortestPath(from: tile(0, 0), to: tile(6, 0)) != nil)
        // A search without an answer walks the whole network, so its nil is kept too.
        #expect(graph.shortestPath(from: tile(0, 0), to: tile(20, 20)) == nil)
        #expect(!graph.reach(from: [tile(0, 0)], upTo: 3).isEmpty)
        #expect(!graph.componentLabels().isEmpty)
    }
    #expect(graph.searches.runs == 4)
}

@Test("a copy shares what is kept until its own roads change")
func aCopySharesWhatIsKeptUntilItsOwnRoadsChange() {
    let graph = ladder()
    #expect(graph.shortestPath(from: tile(0, 0), to: tile(6, 0))?.count == 7)
    var copy = graph
    #expect(copy.searches === graph.searches)
    copy.removeRoad(at: tile(3, 0))
    #expect(copy.shortestPath(from: tile(0, 0), to: tile(6, 0))?.count == 9)
    #expect(graph.shortestPath(from: tile(0, 0), to: tile(6, 0))?.count == 7)
}

@Test("kept paths have a bound and stay right beyond it")
func keptPathsHaveABoundAndStayRightBeyondIt() {
    var graph = RoadGraph()
    for x in 0 ... 70 {
        graph.addRoad(at: tile(x, 0))
    }
    for start in 0 ... 70 {
        for goal in 0 ... 70 {
            #expect(graph.shortestPath(from: tile(start, 0), to: tile(goal, 0))?.count == abs(start - goal) + 1)
        }
    }
    #expect(71 * 71 > RoadSearches.pathLimit)
}

@Test("a save holds no searches, and they don't tell two graphs apart")
func aSaveHoldsNoSearches() throws {
    let graph = ladder()
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    _ = graph.shortestPath(from: tile(0, 0), to: tile(6, 0))
    let keys = try #require(JSONSerialization.jsonObject(with: encoder.encode(graph)) as? [String: Any]).keys
    #expect(Set(keys) == ["roadTiles", "adjacency", "generation"])
    let loaded = try JSONDecoder().decode(RoadGraph.self, from: encoder.encode(graph))
    #expect(loaded == graph)
    #expect(loaded.searches.runs == 0)
    #expect(loaded.shortestPath(from: tile(0, 0), to: tile(6, 0)) == graph.shortestPath(from: tile(0, 0), to: tile(6, 0)))
}

/// A producer whose goods wait for a full cart asks for the way to the
/// store on every tick. That made a large town's tick twice as slow
/// (#320), so this counts the searches, not the time.
@Test("goods that wait for a cart don't search the roads again")
func goodsThatWaitForACartDontSearchTheRoadsAgain() {
    var world = World.fixtureWithTerrain(width: 16, height: 12, fill: .grass, seed: 1)
    // The store is near across the grass and far along the road.
    let road = (0 ... 14).map { tile($0, 3) } + (4 ... 7).map { tile(14, $0) } + (3 ... 13).map { tile($0, 7) }
    for step in road {
        world.roadGraph.addRoad(at: step)
    }
    let hut = addOperational(.lumberjackHut, at: tile(1, 1), in: &world)
    _ = addOperational(.warehouse, at: tile(3, 8), in: &world)
    world.stockpiles[hut]?.deposit(.wood, amount: CarrierConfig.haulMinLoad - 1)
    world.tick()
    let searches = world.roadGraph.searches
    let first = searches.runs
    #expect(first > 0)
    for _ in 0 ..< 50 {
        world.tick()
    }
    #expect(world.carriers.isEmpty)
    #expect(world.buildings[hut]?.haulWaitTicks == 51)
    #expect(world.roadGraph.searches === searches)
    #expect(searches.runs == first)
}

/// Two copies of one game, one of which forgets its searches on every
/// tick. Roads come and go, a placement is taken back, and the game is
/// saved and loaded.
@Test("kept searches never change a game", arguments: [WorldLayout.singleIsland, .archipelago])
func keptSearchesNeverChangeAGame(layout: WorldLayout) throws {
    func reloaded<Value: Codable>(_ value: Value) throws -> Value {
        try JSONDecoder().decode(Value.self, from: JSONEncoder().encode(value))
    }
    var game = World.newGame(layout: layout, seed: 3, difficulty: .normal)
    let center = try #require(game.goodsBuffers(of: .player).first { $0.kind == .townCenter })
    var bot = PlayerBot(center: center, tradesAtMarket: true, firstSteps: PlayerBot.guideSteps)
    var twin = game
    for tick in 1 ... 2000 {
        if tick.isMultiple(of: 50) {
            game.enqueue(.beginUndoStep)
            bot.takeTurn(&game)
            if tick.isMultiple(of: 400), let step = game.undoOffer?.step {
                game.enqueue(.undoPlacement(step: step))
            }
            if tick.isMultiple(of: 350) {
                let roads = game.buildings.values.filter { $0.kind == .road && $0.owner == .player }.sorted { $0.id.raw < $1.id.raw }
                if let road = roads.dropFirst(tick % 7).first { game.enqueue(.demolish(at: road.anchor)) }
            }
            twin.pendingCommands = game.pendingCommands
        }
        if tick == 1001 {
            game = try reloaded(game)
            twin = try reloaded(twin)
        }
        twin.roadGraph = try reloaded(twin.roadGraph)
        game.tick()
        twin.tick()
        if tick.isMultiple(of: 25) {
            try #require(game == twin, "tick \(tick)")
        }
    }
    #expect(game.buildings.count > 30)
}
