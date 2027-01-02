import SceneKit
import Testing
@testable import IsoKitCore

/// Change `add-decorations`, spec `rendering-2_5d` / Paving, hedges and beds join.
@Suite("decorations")
struct DecorTests {
    private func model(_ id: String) throws -> SCNNode {
        try #require(Recipes.all.first { $0.id == id }).build(stage: .finished)
    }

    @Test(
        "a joined piece reaches the tile's edge where its neighbour is and stays inside elsewhere",
        arguments: ["decor-paving", "decor-hedge", "decor-bed"],
        0 ..< 16
    )
    func piecesMeetTheirNeighbours(kind: String, mask: Int) throws {
        let bounds = try CellFit.worldBounds(of: model("\(kind)-c\(mask)"))
        // A hedge's leaves reach into the next tile, so no gap shows between the two.
        let slack: CGFloat = kind == "decor-hedge" ? 0.5 : 0.05
        for (bit, gap) in [(1, 4 - bounds.max.x), (2, 4 - bounds.max.z), (4, bounds.min.x), (8, bounds.min.z)] {
            #expect(mask & bit != 0 ? gap <= 0.02 && gap >= -slack : gap > 0.15, "\(kind)-c\(mask) side \(bit): \(gap)")
        }
    }

    @Test("a tree has leaves in summer and none in winter")
    func treesAreBareInWinter() throws {
        let summer = try CellFit.worldBounds(of: model("decor-tree")), leaves = try leafCount(of: model("decor-tree"))
        let bare = try Snow.$isFalling.withValue(true) { try leafCount(of: model("decor-tree")) }
        #expect(summer.max.y > 4)
        #expect(bare * 10 < leaves, "\(bare) of \(leaves)")
    }

    @Test("the fountain's water moves on with every frame and stands as icicles in winter")
    func waterRuns() throws {
        let fountain = try #require(Recipes.all.first { $0.id == "decor-fountain" })
        let water = try #require(fountain.moving)
        func model(_ frame: Int) -> String {
            let kit = Builder(look: .shipped)
            water.build(kit, frame)
            return fingerprint(kit.root)
        }
        #expect(fountain.operationalFrames == 4)
        #expect(Set((0 ..< 4).map(model)).count == 4)
        #expect(model(4) == model(0), "the last frame leads back to the first")
        #expect(Snow.$isFalling.withValue(true) { Set((0 ..< 4).map(model)).count == 1 })
    }

    @Test("the bench faces +y, or +x with its back to the west")
    func benchFaces() throws {
        for (id, across) in [("decor-bench-s", true), ("decor-bench-e", false)] {
            let bounds = try CellFit.worldBounds(of: model(id))
            #expect((bounds.max.x - bounds.min.x > bounds.max.z - bounds.min.z) == across, "\(id)")
        }
    }

    @Test("people sit on the bench in winter too, so its seat is swept", arguments: ["decor-bench-s", "decor-bench-e"])
    func benchSeatIsSwept(id: String) throws {
        let covers = try Snow.$isFalling.withValue(true) {
            var seat: Set<String> = [], back: Set<String> = []
            try model(id).enumerateHierarchy { node, _ in
                guard let geometry = node.geometry, let material = geometry.materials.first,
                      material.name?.contains("wood") == true
                else { return }
                let snow = material.shaderModifiers?[.surface] ?? ""
                if geometry.boundingBox.max.y < 0.6 { seat.insert(snow) } else { back.insert(snow) }
            }
            return (seat: seat, back: back)
        }
        #expect(covers.seat.count == 1 && covers.back.count == 1)
        #expect(covers.seat != covers.back)
    }

    private func leafCount(of root: SCNNode) -> Int {
        var count = 0
        root.enumerateHierarchy { node, _ in
            guard let geometry = node.geometry, geometry.materials.first?.name?.contains("leaf") == true else { return }
            count += geometry.elements.map(\.primitiveCount).reduce(0, +)
        }
        return count
    }

    @Test("a decoration renders its winter twin and takes no snow overlay")
    func winterTwins() {
        #expect(Recipes.decor.allSatisfy { RenderJob.hasWinterTwin($0) && !RenderJob.takesSnow($0) })
        #expect(Recipes.all.filter(RenderJob.hasWinterTwin).count == Recipes.decor.count)
    }
}
