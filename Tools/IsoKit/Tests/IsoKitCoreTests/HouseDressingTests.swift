import SceneKit
import Testing
@testable import IsoKitCore

/// Three looks per house, change `raise-building-detail` (design D7).
@Suite("House dressing")
struct HouseDressingTests {
    private static let houses = Recipes.set(.rich).filter { $0.entry.hasPrefix("building-house") }

    private func isVariant(_ id: String) -> Bool {
        id.hasPrefix("building-house") && (id.hasSuffix("-v1") || id.hasSuffix("-v2"))
    }

    private func dressing(_ recipe: Recipe) -> [SCNNode] {
        recipe.build(stage: .finished, look: .rich).childNodes.filter { $0.name == HouseDresser.name }
    }

    @Test("the classic set has no variant; the richer one has two per base-age house")
    func onlyTheRichSetHasVariants() {
        #expect(!Recipes.set(.classic).contains { isVariant($0.id) })
        #expect(Recipes.all.contains { isVariant($0.id) } == (Look.shipped == .rich))
        let variants = Recipes.set(.rich).map(\.id).filter(isVariant)
        #expect(variants.count == 24)
        #expect(Set(variants) == Set(HouseLook.baseIDs.flatMap { ["\($0)-v1", "\($0)-v2"] }))
    }

    @Test("variants share the first look's night lights")
    func variantsHaveNoLights() {
        #expect(!Recipes.lit.contains(where: isVariant))
    }

    @Test("every house is dressed and covers none of its panes")
    func everyHouseIsDressed() throws {
        #expect(Self.houses.count == 84)
        for recipe in Self.houses {
            let root = recipe.build(stage: .finished, look: .rich)
            let pieces = root.childNodes.filter { $0.name == HouseDresser.name }
            #expect(pieces.count >= 2, "\(recipe.id): \(pieces.count) pieces")
            let corners = pieces.flatMap { CellFit.corners(of: $0, exact: true) }
            let covered = HouseSite.panes(of: root).filter { HouseSite.covers(corners, $0) }
            #expect(covered.isEmpty, "\(recipe.id): \(covered.count) panes covered")
            let kit = recipe.builder(stage: .finished, look: .rich)
            let site = try #require(HouseSite(kit))
            for piece in pieces where CellFit.corners(of: piece, exact: true).contains(where: { $0.y < 0.1 }) {
                #expect(!site.hidesADoor(piece), "\(recipe.id): a standing piece hides a door")
            }
        }
    }

    @Test("the three looks of a house differ and fit their cells")
    func theThreeLooksDiffer() throws {
        for base in HouseLook.baseIDs {
            var seen: Set<Int> = []
            for id in [base, "\(base)-v1", "\(base)-v2"] {
                let recipe = try #require(Self.houses.first { $0.id == id })
                seen.insert(dressing(recipe).reduce(0) { $0 + CellFit.corners(of: $1, exact: true).count })
                let fitted = CellFit.fitted(recipe, look: .rich)
                #expect(CellFit.problems(in: fitted, look: .rich).isEmpty, "\(CellFit.problems(in: fitted, look: .rich))")
                #expect(RecipeRules.problems(in: recipe, look: .rich).isEmpty)
            }
            #expect(seen.count == 3, "\(base)")
        }
    }

    @Test("a triangle in front of a pane covers it; one below it does not")
    func coveringAPane() {
        let pane = Pane(south: true, plane: 5, along: 2 ... 3, height: 2 ... 3)
        let way = HouseSite.toViewer
        func sheet(_ low: CGFloat, _ high: CGFloat) -> [SCNVector3] {
            let shift = way * (1 / way.z)
            let corners = [(1.5, low), (3.5, low), (3.5, high), (1.5, low), (3.5, high), (1.5, high)]
            return corners.map { SCNVector3($0.0, $0.1, 5) + shift }
        }
        #expect(HouseSite.covers(sheet(1.5, 3.5), pane))
        #expect(!HouseSite.covers(sheet(0, 1), pane))
    }

    @Test("the rose climber is a calm red with fewer blooms than the others")
    func theRoseClimberIsCalm() {
        func blooms(_ blossom: RGB) -> Int {
            let kit = Builder(look: .rich)
            kit.climber(.south(wallZ: 5), along: 2, width: 0.5, height: 3, blossom: blossom)
            let cloth = Finish.namePrefix + Skin.namePrefix + Skin.cloth.rawValue
            return kit.root.childNodes.compactMap(\.geometry)
                .filter { $0.firstMaterial?.name == cloth }
                .reduce(0) { $0 + ($1.sources(for: .vertex).first?.vectorCount ?? 0) }
        }
        #expect(Blossom.rose.red < 0.7)
        #expect(blooms(Blossom.rose) > 0)
        #expect(blooms(Blossom.rose) * 5 < blooms(Blossom.bougainvillea) * 3)
    }

    @Test("a pent roof is laid slate by slate like the roof above it")
    func pentRoofsAreLaidSlate() {
        let kit = Builder(look: .rich)
        kit.pent(SCNVector3(1, 2.6, 1.2), SCNVector3(7, 0, 6.4))
        var geometries: [SCNGeometry] = []
        kit.root.enumerateHierarchy { node, _ in
            if let geometry = node.geometry { geometries.append(geometry) }
        }
        #expect(!geometries.isEmpty)
        #expect(!geometries.contains { $0 is SCNBox })
    }
}
