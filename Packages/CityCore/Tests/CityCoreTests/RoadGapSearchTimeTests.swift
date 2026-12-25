import Testing
@testable import CityCore

/// The longest link offered, diagonally across the largest map, so the
/// search floods as far as it ever does. The 5 ms of the design hold for
/// optimized code; an unoptimized build only guards against a regression of
/// the same order.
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
    let limit: UInt64 = 5_000_000
    #endif
    #expect(fastest < limit, "the search used \(fastest) ns of CPU")
}
