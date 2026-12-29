import CityCore

/// Towns with decorations, for shots and frame times. Debug launches only, like the other seeds.
public extension UITestSeed {
    /// The square the canvas shows: a street through paving on both sides, with a fountain, a
    /// statue, lamps and benches, hedges and flower beds round it, and an avenue of trees up to it.
    static let decorSquare = Footprint(width: 22, height: 9)

    /// `-uiTestSeedDecor`: the town seed with that square on the nearest open ground. With a
    /// `season`, the town ticks on until that season starts.
    static func decorTownWorld(season: Season? = nil) -> World {
        var world = townWorld()
        guard let origin = openSite(decorSquare, in: world) else { return world }
        let at = { (x: Int, y: Int) in TileCoordinate(x: origin.x + x, y: origin.y + y) }
        let street = (0 ..< 22).map { at($0, 4) }
        for tile in street {
            world.enqueue(.place(.road, at: tile))
        }
        let pieces: [(DecorationKind, [TileCoordinate])] = [
            (.paving, (2 ... 6).flatMap { y in (1 ... 8).filter { _ in y != 4 }.map { at($0, y) } }),
            (.fountain, [at(4, 2)]),
            (.statue, [at(4, 6)]),
            (.lamp, [at(1, 3), at(8, 3), at(1, 5), at(8, 5)]),
            (.bench, [at(3, 3), at(6, 3), at(3, 5), at(6, 5)]),
            (.hedge, (0 ... 9).flatMap { [at($0, 1), at($0, 7)] } + [at(0, 2), at(0, 6), at(9, 2), at(9, 6)]),
            (.flowerBed, [at(9, 3), at(9, 5), at(10, 3), at(10, 5), at(2, 6), at(7, 6)]),
            (.tree, (0 ..< 6).flatMap { [at(8 + $0 * 2 + 3, 3), at(8 + $0 * 2 + 3, 5)] })
        ]
        for (kind, tiles) in pieces {
            world.enqueue(.decorate(kind, at: tiles))
        }
        _ = world.tick()
        if let season {
            for _ in 0 ..< CalendarState.ticksPerYear where world.date.season != season {
                _ = world.tick()
            }
        }
        world.camera = Camera(centerX: Double(origin.x + 8), centerY: Double(origin.y + 4), zoom: 1)
        return world
    }

    /// `-uiTestSeedDecor500`: the town seed with `count` pieces of every kind round it, for frame times.
    static func gardenWorld(count: Int = 500) -> World {
        var world = townWorld()
        let center = TileCoordinate(x: Int(world.camera.centerX), y: Int(world.camera.centerY))
        let mix: [DecorationKind] = [.paving, .tree, .paving, .hedge, .flowerBed, .paving, .lamp, .tree, .bench]
        var placed = 0
        for ring in 0 ..< max(world.mapWidth, world.mapHeight) where placed < count {
            for dy in -ring ... ring {
                for dx in -ring ... ring where max(abs(dx), abs(dy)) == ring && placed < count {
                    let tile = TileCoordinate(x: center.x + dx, y: center.y + dy)
                    let kind: DecorationKind = placed % 100 == 50 ? .fountain : placed % 100 == 99 ? .statue : mix[placed % mix.count]
                    guard world.decorationRejection(kind, at: tile) == nil else { continue }
                    world.enqueue(.decorate(kind, at: [tile]))
                    _ = world.tick()
                    placed += 1
                }
            }
        }
        world.camera.zoom = 0.5
        return world
    }

    /// The closest `size` of free ground to the camera, ring by ring; a piece clears a forest tile.
    private static func openSite(_ size: Footprint, in world: World) -> TileCoordinate? {
        let center = TileCoordinate(x: Int(world.camera.centerX), y: Int(world.camera.centerY))
        for ring in 0 ..< max(world.mapWidth, world.mapHeight) {
            for dy in -ring ... ring {
                for dx in -ring ... ring where max(abs(dx), abs(dy)) == ring {
                    let origin = TileCoordinate(x: center.x + dx - size.width / 2, y: center.y + dy - size.height / 2)
                    let free = size.tiles(anchor: origin).allSatisfy { world.decorationRejection(.tree, at: $0) == nil }
                    if free { return origin }
                }
            }
        }
        return nil
    }
}
