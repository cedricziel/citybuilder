import SceneKit
import Testing
@testable import IsoKitCore

/// Winter's art (#867). None of these render, so they run in CI.
struct SnowTests {
    private static let sample = ["building-house", "building-house-modern", "building-town-center", "building-temple-garden"]

    private func recipe(_ id: String) throws -> Recipe {
        try #require(Recipes.all.first { $0.id == id })
    }

    private func build(_ id: String, snow: Bool) throws -> SCNNode {
        let recipe = try recipe(id)
        return Snow.$isFalling.withValue(snow) { recipe.build(stage: .finished, look: .rich) }
    }

    private func shaders(_ root: SCNNode) -> [String] {
        var found: [String] = []
        root.enumerateHierarchy { node, _ in
            found += (node.geometry?.materials ?? []).compactMap { $0.shaderModifiers?[.surface] }
        }
        return found
    }

    private let lies = "_surface.diffuse.rgb = mix(_surface.diffuse.rgb, \(Snow.albedo), cover);"

    @Test("summer's model is the same before and after a winter one, and carries no snow", arguments: sample)
    func summerIsUntouched(id: String) throws {
        let before = try fingerprint(build(id, snow: false))
        let winter = try fingerprint(build(id, snow: true))
        #expect(try fingerprint(build(id, snow: false)) == before)
        #expect(winter != before)
        #expect(try !shaders(build(id, snow: false)).contains { $0.contains("cover") })
        #expect(try shaders(build(id, snow: true)).contains { $0.contains(lies) })
    }

    @Test("wall joints and window bars hold only a dusting", arguments: ["building-town-center", "building-house"])
    func jointsAndBarsAreDusted(id: String) throws {
        let dusted = try shaders(build(id, snow: true)).filter { $0.contains("cover *= 0.12;") }
        #expect(!dusted.isEmpty)
    }

    @Test("the pond freezes: its ice takes no snow")
    func pondIsIce() throws {
        var bare = 0
        try build("building-temple-garden", snow: true).enumerateHierarchy { node, _ in
            guard let uvs = node.geometry?.sources(for: .texcoord).first else { return }
            uvs.data.withUnsafeBytes { bytes in
                let values = bytes.bindMemory(to: SIMD2<Float>.self)
                bare += values.count { $0.y == Snow.bare }
            }
        }
        #expect(bare > 0)
    }

    @Test("a roof pool freezes too")
    func roofPoolIsIce() throws {
        let pooled = Recipes.all.filter { $0.id.hasPrefix("building-house") && $0.id.hasSuffix("modern-mediterranean") }
        let ids = try pooled.map(\.id).filter { id in
            var bare = false
            try build(id, snow: true).enumerateHierarchy { node, _ in
                guard node.geometry?.materials.first?.name?.hasSuffix(Skin.cloth.rawValue) == true,
                      let uvs = node.geometry?.sources(for: .texcoord).first
                else { return }
                uvs.data.withUnsafeBytes { bytes in
                    bare = bare || bytes.bindMemory(to: SIMD2<Float>.self).contains { $0.y == Snow.bare }
                }
            }
            return bare
        }
        #expect(!ids.isEmpty)
    }

    @Test("a snowy roof has a cooler line under its ridge")
    func ridgesAreOutlined() throws {
        #expect(try shaders(build("building-house", snow: true)).contains { $0.contains(Snow.ridge) })
        #expect(try !shaders(build("building-house", snow: false)).contains { $0.contains(Snow.ridge) })
    }

    @Test("a tower's pyramid roof takes snow")
    func pyramidRoofsTakeSnow() throws {
        var bare = 0, roofs = 0
        try build("building-town-center-mediterranean", snow: true).enumerateHierarchy { node, _ in
            guard node.geometry is SCNPyramid else { return }
            roofs += 1
            if node.geometry?.materials.first?.shaderModifiers?[.surface]?.contains(lies) != true { bare += 1 }
        }
        #expect(roofs > 0)
        #expect(bare == 0)
    }

    @Test("a porch roof takes snow", arguments: ["building-toolsmith", "building-house-tier2"])
    func porchRoofsTakeSnow(id: String) throws {
        var bare = 0, porches = 0
        try build(id, snow: true).enumerateHierarchy { node, _ in
            guard node.geometry is SCNBox, node.geometry?.materials.first?.name == Finish.namePrefix + "\(Finish.planks)"
            else { return }
            porches += 1
            if node.geometry?.materials.first?.shaderModifiers?[.surface]?.contains(lies) != true { bare += 1 }
        }
        #expect(porches > 0)
        #expect(bare == 0)
    }

    @Test("only the monument's stages take snow: it stands unfinished for seasons")
    func monumentStagesTakeSnow() throws {
        #expect(try RenderJob.stagesTakeSnow(recipe("building-monument")))
        #expect(Recipes.all.filter(RenderJob.stagesTakeSnow).map(\.id) == ["building-monument"])
    }

    @Test("roads, ruins and figures take no snow")
    func whatTakesSnow() throws {
        #expect(try RenderJob.takesSnow(recipe("building-house")))
        #expect(!Recipes.all.filter { $0.id.hasPrefix("building-road") }.contains(where: RenderJob.takesSnow))
        #expect(!Recipes.all.filter { $0.id.hasPrefix("building-ruins") }.contains(where: RenderJob.takesSnow))
        #expect(!Recipes.all.filter(\.unit).contains(where: RenderJob.takesSnow))
    }
}
