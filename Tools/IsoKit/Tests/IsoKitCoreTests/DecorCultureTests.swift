import SceneKit
import Testing
@testable import IsoKitCore

/// Change `add-decorations`, spec `rendering-2_5d` / Decorations follow the culture.
@Suite("decorations of the cultures")
struct DecorCultureTests {
    static let cultures = ["mediterranean", "east-asian", "middle-eastern"]
    private static let pieces = [
        "decor-tree", "decor-tree-v1", "decor-tree-v2", "decor-lamp", "decor-statue", "decor-fountain"
    ]

    private static func name(_ piece: String, _ culture: String) -> String {
        guard let variant = piece.range(of: "-v", options: .backwards) else { return "\(piece)-\(culture)" }
        return "\(piece[..<variant.lowerBound])-\(culture)\(piece[variant.lowerBound...])"
    }

    private func recipe(_ id: String) throws -> Recipe {
        try #require(Recipes.all.first { $0.id == id }, "no recipe \(id)")
    }

    @Test("each culture has its tree, lamp, statue and fountain on the northern footprint", arguments: cultures)
    func sameFootprints(culture: String) throws {
        for piece in Self.pieces {
            let own = try recipe(Self.name(piece, culture)), northern = try recipe(piece)
            #expect(own.cell.footprint == northern.cell.footprint, "\(own.id)")
            #expect(own.cell.rows == northern.cell.rows, "\(own.id)")
            #expect(own.operationalFrames == northern.operationalFrames, "\(own.id)")
        }
    }

    /// People stand at the middle of the four sides, so the rim they stand at stays where it is.
    @Test("a culture's fountain keeps the northern fountain's ground", arguments: cultures)
    func sameRim(culture: String) throws {
        let own = try CellFit.worldBounds(of: recipe("decor-fountain-\(culture)").build(stage: .finished))
        let northern = try CellFit.worldBounds(of: recipe("decor-fountain").build(stage: .finished))
        for (mine, theirs) in [
            (own.min.x, northern.min.x),
            (own.min.z, northern.min.z),
            (own.max.x, northern.max.x),
            (own.max.z, northern.max.z)
        ] {
            #expect(abs(mine - theirs) < 0.25, "\(culture)")
        }
    }

    @Test("a culture's fountain runs, and freezes in winter", arguments: cultures)
    func waterRuns(culture: String) throws {
        let water = try #require(recipe("decor-fountain-\(culture)").moving)
        func model(_ frame: Int) -> String {
            let kit = Builder(look: .shipped)
            water.build(kit, frame)
            return fingerprint(kit.root)
        }
        #expect(Set((0 ..< 4).map(model)).count == 4)
        #expect(Snow.$isFalling.withValue(true) { Set((0 ..< 4).map(model)).count == 1 })
    }
}
