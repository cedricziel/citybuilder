import Testing
@testable import CityCore
@testable import CityUI

// Which tiles a drag fills. Spec: `platform-shells` / A row with one finger.

private func at(_ x: Int, _ y: Int) -> TileCoordinate {
    TileCoordinate(x: x, y: y)
}

private func row(
    _ kind: DecorationKind, _ start: TileCoordinate, _ end: TileCoordinate, roads: Set<TileCoordinate> = []
) -> [TileCoordinate] {
    DecorRow.tiles(kind, from: start, to: end) { roads.contains($0) }
}

@Test("a hedge fills every tile along the nearest axis, trees and lamps every second one")
func aRowKeepsToTheNearestAxis() {
    #expect(row(.hedge, at(2, 2), at(6, 3)) == (2 ... 6).map { at($0, 2) })
    #expect(row(.hedge, at(2, 6), at(3, 2)) == [6, 5, 4, 3, 2].map { at(2, $0) })
    #expect(row(.tree, at(2, 2), at(6, 2)) == [at(2, 2), at(4, 2), at(6, 2)])
    #expect(row(.lamp, at(2, 2), at(2, 5)) == [at(2, 2), at(2, 4)])
}

@Test("paving fills the square between start and end")
func pavingFillsASquare() {
    let square = row(.paving, at(4, 3), at(1, 1))
    #expect(square.count == 12)
    #expect(Set(square).count == 12)
    #expect(square.allSatisfy { (1 ... 4).contains($0.x) && (1 ... 3).contains($0.y) })
}

@Test("an avenue stands on both sides of the road, every second tile")
func anAvenueHasTwoSides() {
    let roads = Set((2 ... 6).map { at($0, 5) })
    #expect(row(.tree, at(2, 5), at(6, 5), roads: roads) == [at(2, 4), at(2, 6), at(4, 4), at(4, 6), at(6, 4), at(6, 6)])
    // The finger may run beside the road.
    #expect(row(.tree, at(2, 5), at(6, 6), roads: roads).count == 6)
}

@Test("a row goes round a bend, never on the road and never twice on a tile")
func aRowFollowsABend() {
    let roads = Set((2 ... 6).map { at($0, 5) } + (6 ... 9).map { at(6, $0) })
    let tiles = row(.hedge, at(2, 5), at(6, 9), roads: roads)

    #expect(Set(tiles).count == tiles.count)
    #expect(tiles.allSatisfy { !roads.contains($0) })
    #expect(tiles.contains(at(3, 4)))
    #expect(tiles.contains(at(7, 8)))
    #expect(tiles.contains(at(5, 8)))
}

@Test("at a junction nothing stands on the branch")
func aJunctionKeepsItsBranchFree() {
    let roads = Set((2 ... 6).map { at($0, 5) } + [at(4, 4), at(4, 3)])
    let tiles = row(.hedge, at(2, 5), at(6, 5), roads: roads)

    #expect(!tiles.contains(at(4, 4)))
    #expect(tiles.contains(at(3, 4)))
    #expect(tiles.contains(at(4, 6)))
}

@Test("a finger far from the road keeps the row on the road it began on")
func aFarFingerDoesNotJumpRoads() {
    // Two streets ten tiles apart, joined at their far west end.
    let roads = Set((0 ... 10).map { at($0, 2) } + (0 ... 10).map { at($0, 12) } + (3 ... 11).map { at(0, $0) })
    let tiles = row(.hedge, at(4, 2), at(8, 7), roads: roads)

    #expect(tiles.allSatisfy { $0.y == 1 || $0.y == 3 })
    #expect(tiles.map(\.x).max() == 8)
}
