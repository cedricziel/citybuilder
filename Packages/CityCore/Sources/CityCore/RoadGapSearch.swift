import Foundation

/// The search for a missing road link over one island (show-the-road-gap
/// D1). A road costs nothing, a free tile one missing tile, a refused tile
/// one refusal. Ways are ordered by refusals, missing tiles, tiles in all,
/// then row and column, so a way without refusals always comes first, and
/// the same world gives the same way.
struct RoadGapSearch {
    private struct Step {
        let tile: TileCoordinate
        let parent: Int?
        let refused: Int
        let missing: Int
        let length: Int

        /// Tiles to build, refused ones included.
        var tiles: Int {
            refused + missing
        }
    }

    /// What a tile is to the way, asked once per tile.
    private enum Ground {
        case unknown, road, free, refused, elsewhere
    }

    private let world: World
    private let island: IslandID
    private let tileToIsland: [TileCoordinate: IslandID]
    private var steps: [Step] = []
    /// An entry of the heap: the order of a step as one number.
    private struct Entry {
        let order: UInt64
        let step: Int

        func comesBefore(_ other: Entry) -> Bool {
            (order, step) < (other.order, other.step)
        }
    }

    /// A binary heap, the best way on top.
    private var open: [Entry] = []
    /// By `row * width + column`.
    private var ground: [Ground]
    /// The fewest tiles to build with which each tile has entered the heap.
    private var reached: [Int]

    init(world: World, island: IslandID, tileToIsland: [TileCoordinate: IslandID]) {
        self.world = world
        self.island = island
        self.tileToIsland = tileToIsland
        ground = Array(repeating: .unknown, count: world.mapWidth * world.mapHeight)
        reached = Array(repeating: .max, count: ground.count)
    }

    /// Why a road is refused on `tile`, nil when it may be built or is there.
    func rejection(at tile: TileCoordinate) -> PlacementRejection? {
        if world.roadGraph.isConnected(tile) { return nil }
        return world.siteRejection(.road, at: tile, for: .player, tileToIsland: tileToIsland)
    }

    mutating func start(at tile: TileCoordinate) {
        visit(tile, from: nil)
    }

    /// The best way of at most `RoadGap.maximumTiles` to one of `goals`,
    /// from its start; nil when there is none.
    mutating func way(to goals: Set<TileCoordinate>) -> [TileCoordinate]? {
        while let index = pop() {
            let step = steps[index]
            if goals.contains(step.tile) { return way(endingAt: index) }
            let (x, y) = (step.tile.x, step.tile.y)
            visit(TileCoordinate(x: x, y: y - 1), from: index)
            visit(TileCoordinate(x: x - 1, y: y), from: index)
            visit(TileCoordinate(x: x + 1, y: y), from: index)
            visit(TileCoordinate(x: x, y: y + 1), from: index)
        }
        return nil
    }

    private func way(endingAt end: Int) -> [TileCoordinate] {
        var way: [TileCoordinate] = []
        var index: Int? = end
        while let current = index {
            way.append(steps[current].tile)
            index = steps[current].parent
        }
        return way.reversed()
    }

    private func slot(of tile: TileCoordinate) -> Int {
        tile.y * world.mapWidth + tile.x
    }

    private mutating func ground(at tile: TileCoordinate) -> Ground {
        let at = slot(of: tile)
        if ground[at] == .unknown {
            // Water may lie across a way; other islands, and their towns, never.
            ground[at] = if tileToIsland[tile].map({ $0 != island }) ?? false {
                .elsewhere
            } else if world.roadGraph.isConnected(tile) {
                .road
            } else {
                rejection(at: tile) == nil ? .free : .refused
            }
        }
        return ground[at]
    }

    private mutating func visit(_ tile: TileCoordinate, from parent: Int?) {
        guard world.contains(tile) else { return }
        let previous = parent.map { steps[$0] }
        // Most neighbours are settled already.
        if let previous, reached[slot(of: tile)] <= previous.tiles { return }
        let ground = ground(at: tile)
        guard ground != .elsewhere else { return }
        let step = Step(
            tile: tile,
            parent: parent,
            refused: (previous?.refused ?? 0) + (ground == .refused ? 1 : 0),
            missing: (previous?.missing ?? 0) + (ground == .free ? 1 : 0),
            // Along its own road, the start is free.
            length: previous.map { $0.length + 1 } ?? (ground == .road ? 0 : 1)
        )
        // A later way to a tile is never better, since ways are taken best
        // first. It is kept only if it leaves more room under the limit.
        guard step.tiles <= RoadGap.maximumTiles, step.tiles < reached[slot(of: tile)] else { return }
        reached[slot(of: tile)] = step.tiles
        steps.append(step)
        push(step)
    }

    /// Refusals, missing tiles, tiles in all, row, column, from the highest
    /// bits down.
    private func order(of step: Step) -> UInt64 {
        var order = UInt64(step.refused) << 48 | UInt64(step.missing) << 36
        order |= UInt64(step.length) << 24 | UInt64(step.tile.y) << 12
        return order | UInt64(step.tile.x)
    }

    private mutating func push(_ step: Step) {
        open.append(Entry(order: order(of: step), step: steps.count - 1))
        var child = open.count - 1
        while child > 0 {
            let parent = (child - 1) / 2
            guard open[child].comesBefore(open[parent]) else { return }
            open.swapAt(child, parent)
            child = parent
        }
    }

    private mutating func pop() -> Int? {
        guard let best = open.first else { return nil }
        let last = open.removeLast()
        guard !open.isEmpty else { return best.step }
        open[0] = last
        var parent = 0
        var next = firstEntry(under: parent)
        while next != parent {
            open.swapAt(parent, next)
            parent = next
            next = firstEntry(under: parent)
        }
        return best.step
    }

    /// Whichever of `parent` and its children comes first.
    private func firstEntry(under parent: Int) -> Int {
        var first = parent
        let left = 2 * parent + 1, right = left + 1
        if left < open.count, open[left].comesBefore(open[first]) { first = left }
        if right < open.count, open[right].comesBefore(open[first]) { first = right }
        return first
    }
}
