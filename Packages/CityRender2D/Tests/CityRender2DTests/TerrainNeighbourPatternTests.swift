import CityCore
import Foundation
import Testing
@testable import CityRender2D

/// Every kind a tile can stand on among every mix of its eight neighbours (issue #722). Forest and
/// mountain blend as grass, so three kinds cover them.
@Suite("Every neighbour pattern")
struct TerrainNeighbourPatternTests {
    private static let kinds: [TerrainType] = [.grass, .beach, .water]
    private static let centre = TileCoordinate(x: 1, y: 1)
    /// The corners of a tile, N, E, S, W, the order of the mask bits.
    private static let corners = [(0, 0), (1, 0), (1, 1), (0, 1)]

    private struct Drawn {
        let own: TerrainType
        let transition: TerrainTransition?
        /// What the scene's cached map picks for the same tile.
        let cached: TerrainTransition?
        /// The terrain the vertex rules give the tile's four corners.
        let ground: [TerrainType]
    }

    private static func patterns() -> [Drawn] {
        kinds.flatMap { own in
            (0 ..< 6561).map { pattern in
                var rest = pattern
                let tiles = (0 ..< 9).map { index in
                    guard index != 4 else { return own }
                    defer { rest /= 3 }
                    return kinds[rest % 3]
                }
                let terrain: (TileCoordinate) -> TerrainType? = { coord in
                    guard (0 ..< 3).contains(coord.x), (0 ..< 3).contains(coord.y) else { return nil }
                    return tiles[coord.y * 3 + coord.x]
                }
                let ground = corners.compactMap { offset in
                    TerrainCorners.vertex(TileCoordinate(x: centre.x + offset.0, y: centre.y + offset.1), terrain: terrain)
                }
                return Drawn(
                    own: own,
                    transition: TerrainCorners.transition(at: centre, terrain: terrain),
                    cached: TerrainTransitionMap(width: 3, height: 3, grid: tiles).transition(at: centre),
                    ground: ground
                )
            }
        }
    }

    @Test("the drawn tile shows its corners' ground, so no edge of it stands out against a neighbour")
    func cornersMatchTheGround() {
        let wrong = Self.patterns().filter { drawn in
            let shown = (0 ..< 4).map { bit -> TerrainType in
                guard let transition = drawn.transition else { return drawn.own }
                return transition.mask & (1 << bit) != 0 ? transition.upper : transition.lower
            }
            return shown != drawn.ground
        }
        #expect(wrong.isEmpty, "\(wrong.count) patterns, such as \(String(describing: wrong.first))")
    }

    @Test("the cached map picks the same tile")
    func cachedMapAgrees() {
        let wrong = Self.patterns().filter { $0.cached != $0.transition }
        #expect(wrong.isEmpty, "\(wrong.count) patterns, such as \(String(describing: wrong.first))")
    }

    @Test("a blended tile still shows its own kind of ground")
    func ownKindStaysVisible() {
        let wrong = Self.patterns().filter { drawn in
            drawn.transition.map { drawn.own != $0.upper && drawn.own != $0.lower } ?? false
        }
        #expect(wrong.isEmpty, "\(wrong.count) patterns, such as \(String(describing: wrong.first))")
    }

    @Test("every transition a pattern picks has its art, in every season")
    func artExists() {
        let resources = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Resources")
        let transitions = Self.patterns().compactMap(\.transition)
        let names = Set(transitions.flatMap { transition in Season.allCases.map { transition.assetName(in: $0) } })
        let missing = names.flatMap { ["\($0).png", "\($0)@2x.png"] }
            .filter { file in
                !["Kit.atlas", "SnowShore.atlas"].contains { atlas in
                    FileManager.default.fileExists(atPath: resources.appendingPathComponent("\(atlas)/\(file)").path)
                }
            }
        #expect(missing.isEmpty, "\(missing.sorted())")
        for name in names {
            guard case .success = SpriteName.validate(name) else {
                Issue.record("\(name) is not a valid sprite name")
                continue
            }
        }
    }
}
