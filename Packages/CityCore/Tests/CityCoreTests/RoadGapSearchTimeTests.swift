import Testing
@testable import CityCore

/// The longest link offered, diagonally across the largest map, so the
/// search floods as far as it ever does. The design aims at 5 ms; the query
/// runs once per tap, so the limits only catch a runaway search: 10 ms
/// optimized, leaving room for a shared core, and 250 ms unoptimized.
@Test("the longest link on the largest map is found fast")
func longestLinkOnTheLargestMapIsFoundFast() {
    var world = joinedWorld(width: ArchipelagoGenerator.width, height: ArchipelagoGenerator.height)
    let sawmill = put(.sawmill, 1, 1, in: &world)
    put(.townCenter, 39, 24, in: &world)
    layRoads(row(3, 1 ... 3) + row(27, 40 ... 42), in: &world)
    #expect(world.roadGap(of: sawmill)?.tiles.count == RoadGap.maximumTiles)

    // The best of several runs, in CPU time: the suite runs in parallel.
    let fastest: UInt64 = (0 ..< 20).map { _ -> UInt64 in
        let start = threadCPUNanoseconds()
        _ = world.roadGap(of: sawmill)
        return threadCPUNanoseconds() - start
    }.min() ?? 0

    #if DEBUG
    let limit: UInt64 = 250_000_000
    #else
    let limit: UInt64 = 10_000_000
    #endif
    #expect(fastest < limit, "the search used \(fastest) ns of CPU")
}
