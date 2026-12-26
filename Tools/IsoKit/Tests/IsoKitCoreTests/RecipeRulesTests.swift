import Foundation
import SceneKit
import Testing
@testable import IsoKitCore

/// Static rules every recipe must satisfy. None of these render, so they run in CI.
struct RecipeRulesTests {
    @Test("scenario: Recipes cannot add lights")
    func recipesCannotAddLights() {
        let lamp = MovingPart(name: "lamp") { kit, _ in
            let node = SCNNode()
            node.light = SCNLight()
            kit.root.addChildNode(node)
        }
        let recipe = Recipe(
            id: "building-test-lamp",
            cell: SpriteCell(footprint: 1, heightPx: 64),
            operationalFrames: 2,
            moving: lamp
        ) { kit, _ in
            kit.block(SCNVector3(0.5, 0, 0.5), SCNVector3(3.5, 2, 3.5), .plaster)
        }
        #expect(RecipeRules.problems(in: recipe) == [
            "building-test-lamp lamp frame 0: adds a light",
            "building-test-lamp lamp frame 1: adds a light"
        ])
    }

    @Test("scenario: Recipes use shared finishes")
    func recipesUseSharedFinishes() {
        let recipe = Recipe(
            id: "building-test-paint",
            cell: SpriteCell(footprint: 1, heightPx: 64),
            constructionFrames: 1,
            customStages: true
        ) { kit, stage in
            // A single node in every look, so there is one material to replace.
            let box = kit.add(
                SCNBox(width: 3, height: 2, length: 3, chamferRadius: 0), Finish.plaster.material(), at: SCNVector3(2, 1, 2)
            )
            if stage == .constructing(0) { box.geometry?.materials = [SCNMaterial()] }
        }
        #expect(RecipeRules.problems(in: recipe) == ["building-test-paint constructing-0: material unnamed is outside the finish set"])
    }

    /// A lit window baked into the day sprite glows at noon and outshines the night lights.
    @Test("scenario: Day sprites never glow")
    func daySpritesNeverGlow() {
        let lamp = Recipe(id: "building-test-lamp", cell: SpriteCell(footprint: 1, heightPx: 64)) { kit, _ in
            let pane = kit.block(SCNVector3(0.5, 0, 0.5), SCNVector3(3.5, 2, 3.5), .glass)
            pane.geometry?.firstMaterial?.emission.contents = NSColor.orange
        }
        #expect(RecipeRules.problems(in: lamp).contains { $0.contains("glows") })
    }

    /// Flames light themselves, so a fire reads at night; only an effect may burn, never a building.
    @Test("scenario: Only effects may use the self-lit flame finish")
    func onlyEffectsBurn() {
        func recipe(_ id: String) -> Recipe {
            Recipe(id: id, cell: SpriteCell(footprint: 1, heightPx: 64), constructionFrames: 0) { kit, _ in
                kit.block(SCNVector3(1, 0, 1), SCNVector3(3, 2, 3), .flame(.orange))
            }
        }
        #expect(RecipeRules.problems(in: recipe("effect-test-fire")).isEmpty)
        #expect(RecipeRules.problems(in: recipe("building-test-fire")) == [
            "building-test-fire finished: material finish:flame is self-lit outside an effect"
        ])
    }

    /// A self-lit flame casts no shadow, so its cell needs no room for one.
    @Test("scenario: geometry that casts no shadow needs no room for one")
    func shadowlessGeometryNeedsNoShadowRoom() {
        func tower(castsShadow: Bool) -> Recipe {
            Recipe(
                id: "effect-test-tower", cell: SpriteCell(footprint: 1, heightPx: 160, widthPx: 32), constructionFrames: 0,
                operationalFrames: 1, moving: MovingPart(name: "tower") { kit, _ in
                    kit.block(SCNVector3(3.6, 0, 3.6), SCNVector3(3.8, 12, 3.8), .flame(.orange)).castsShadow = castsShadow
                }, plot: nil, unit: true
            ) { _, _ in }
        }
        #expect(CellFit.problems(in: tower(castsShadow: true)).contains { $0.contains("shadow") })
        #expect(!CellFit.problems(in: tower(castsShadow: false)).contains { $0.contains("shadow") })
    }

    @Test("every shipped recipe passes the rules at every stage and moving-part frame")
    func shippedRecipesPassTheRules() {
        #expect(Recipes.all.flatMap { RecipeRules.problems(in: $0) }.isEmpty)
    }

    @Test("scenario: A recipe taller than its cell is rejected")
    func tallRecipeIsRejected() {
        let tower = Recipe(id: "building-test-tower", cell: SpriteCell(footprint: 2, heightPx: 112)) { kit, _ in
            kit.block(SCNVector3(2, 0, 2), SCNVector3(6, 30, 6), .ashlar)
        }
        let problems = CellFit.problems(in: tower)
        #expect(problems.contains { $0.contains("building-test-tower") && $0.contains("top") })
    }

    @Test("scenario: A building's shadow fits its cell")
    func shadowFitsItsCell() {
        let tower = Recipe(id: "building-test-tower", cell: SpriteCell(footprint: 2, heightPx: 320)) { kit, _ in
            kit.block(SCNVector3(3, 0, 3), SCNVector3(5, 16, 5), .ashlar)
        }
        #expect(CellFit.problems(in: tower).contains { $0.contains("shadow") })
        let roomy = CellFit.roomForShadow(tower)
        #expect(roomy.cell.widthPx > tower.cell.widthPx && roomy.cell.widthPx % 16 == 0)
        #expect(roomy.cell.heightPx == tower.cell.heightPx)
        #expect(CellFit.problems(in: roomy).isEmpty, "\(CellFit.problems(in: roomy))")
        #expect(CellFit.roomForShadow(roomy).cell == roomy.cell)
    }

    @Test("every shipped recipe fits its cell")
    func shippedRecipesFit() {
        for recipe in Recipes.all {
            #expect(CellFit.problems(in: recipe).isEmpty, "\(CellFit.problems(in: recipe))")
        }
    }

    @Test("a 2x2 cell is 128 points wide and its anchor sits at the bottom centre")
    func twoByTwoCellGeometry() {
        let cell = SpriteCell(footprint: 2, heightPx: 112)
        #expect(cell.widthPx == 128)
        let anchor = Projection.screen(SCNVector3(8, 0, 8), in: cell)
        #expect(abs(anchor.x - 64) < 0.001)
        #expect(abs(anchor.y) < 0.001)
        let topCorner = Projection.screen(SCNVector3(0, 0, 0), in: cell)
        #expect(abs(topCorner.y - 64) < 0.001)
    }

    @Test("a narrow cell keeps its anchor at the bottom centre")
    func narrowCellGeometry() {
        let cell = SpriteCell(footprint: 1, heightPx: 30, widthPx: 24)
        #expect(cell.widthPx == 24)
        let anchor = Projection.screen(SCNVector3(4, 0, 4), in: cell)
        #expect(abs(anchor.x - 12) < 0.001)
        #expect(abs(anchor.y) < 0.001)
    }

    /// The game starts chimney smoke at this point, so it must follow the chimney the recipe builds.
    @Test("a recipe's chimney anchor is its chimney top, as fractions of the sprite")
    func chimneyAnchorIsTheChimneyTop() throws {
        let hut = Recipe(id: "building-test-hut", cell: SpriteCell(footprint: 2, heightPx: 128), constructionFrames: 0) { kit, _ in
            kit.chimney(x: 8, depth: 8, from: 0, to: 4)
        }
        let anchor = try #require(hut.chimneyAnchor)
        let top = Projection.screen(SCNVector3(8, 4, 8), in: hut.cell)
        #expect(abs(anchor.x - 0.5) < 0.001)
        #expect(abs(anchor.y - (1 - top.y / 128)) < 0.001)
        #expect(Recipe(id: "building-test-shed", cell: SpriteCell(footprint: 1, heightPx: 64)) { _, _ in }.chimneyAnchor == nil)
    }

    /// Inhabited houses smoke, so every house look needs a chimney for the smoke to rise from.
    @Test("every house tier and culture look has a chimney anchor")
    func everyHouseHasAChimneyAnchor() {
        let houses = Recipes.all.filter { $0.entry.hasPrefix("building-house") }
        #expect(houses.count >= 12)
        #expect(houses.filter { $0.chimneyAnchor == nil }.map(\.id).isEmpty)
    }

    /// With two chimneys the smoke rises from the one on the visible side.
    @Test("the chimney anchor is the chimney nearest the viewer")
    func chimneyAnchorPrefersTheVisibleChimney() throws {
        let hut = Recipe(id: "building-test-hut", cell: SpriteCell(footprint: 2, heightPx: 128), constructionFrames: 0) { kit, _ in
            kit.chimney(x: 2, depth: 2, from: 0, to: 6)
            kit.chimney(x: 6, depth: 6, from: 0, to: 4)
        }
        let expected = Projection.screen(SCNVector3(6, 4, 6), in: hut.cell)
        let anchor = try #require(hut.chimneyAnchor)
        // Both chimneys sit on the same screen column, so the height tells them apart.
        #expect(abs(anchor.x - expected.x / 128) < 0.001)
        #expect(abs(anchor.y - (1 - expected.y / 128)) < 0.001)
    }

    /// A unit's feet and baked shadow have no plot to hide a cut, so both must stay inside the cell.
    @Test("a unit whose feet or shadow cross the bottom or side edge does not fit")
    func unitFeetAndShadowStayInTheCell() {
        func post(_ base: SCNVector3, height: CGFloat) -> Recipe {
            Recipe(
                id: "walker-test", entry: "walker", cell: SpriteCell(footprint: 1, heightPx: 40, widthPx: 32),
                constructionFrames: 0, operationalFrames: 1,
                moving: MovingPart(name: "gait") { kit, _ in
                    kit.block(base, base + SCNVector3(0.1, height, 0.1), .wood)
                },
                plot: nil, unit: true
            ) { _, _ in }
        }
        // Standing 5 pt up at the centre, a 1 m post and its shadow fit.
        #expect(CellFit.problems(in: post(SCNVector3(3.33, 0, 3.33), height: 1)).isEmpty)
        // At the bottom vertex its foot is on the bottom edge's far side.
        #expect(!CellFit.problems(in: post(SCNVector3(4.0, 0, 4.0), height: 1)).isEmpty)
        // A 3.5 m post throws its shadow past the right edge, though the post itself fits.
        #expect(!CellFit.problems(in: post(SCNVector3(3.33, 0, 3.33), height: 3.5)).isEmpty)
    }

    /// A unit has no plot overhang to crop, so any of it past the edge is clipped; the sail counts too.
    @Test("a unit whose moving part crosses the cell edge does not fit")
    func unitCellFitIsStrict() {
        let ship = Recipe(
            id: "ship-test", entry: "ship", cell: SpriteCell(footprint: 1, heightPx: 72),
            constructionFrames: 0, operationalFrames: 1,
            moving: MovingPart(name: "sail") { kit, _ in kit.block(SCNVector3(4.0, 0, 0), SCNVector3(4.1, 1, 0.1), .wood) },
            plot: nil, unit: true
        ) { kit, _ in kit.block(SCNVector3(1.5, 0, 1.5), SCNVector3(2.5, 1, 2.5), .wood) }
        #expect(!CellFit.problems(in: ship).isEmpty)
    }

    /// A bare band in a texture shows as a stripe wherever it repeats (the slate courses left one).
    /// Joints between blocks may be bare; a whole bare row may not.
    @Test("no finish texture has a bare row")
    func finishTexturesHaveNoBareRow() throws {
        let textures: [(String, CGImage)] = [
            ("plaster", Tex.plaster), ("timber", Tex.timber), ("rubble", Tex.rubble), ("ashlar", Tex.ashlar),
            ("planks", Tex.planks), ("thatch", Tex.thatchStraw), ("tile", Tex.tile), ("slate", Tex.slate),
            ("cobbles", Tex.cobbles), ("wood", Tex.wood), ("yard", Tex.yard), ("rock", Tex.rock), ("brick", Tex.brick)
        ]
        for (name, image) in textures {
            let size = Tex.size
            var pixels = [UInt8](repeating: 0, count: size * size * 4)
            let ctx = try #require(CGContext(
                data: &pixels, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size * 4,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ))
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: size, height: size))
            let bareRows = (0 ..< size).filter { row in
                (0 ..< size).allSatisfy { pixels[(row * size + $0) * 4 + 3] == 0 }
            }
            #expect(bareRows.isEmpty, "\(name) has bare rows \(bareRows)")
        }
    }

    /// The renderer centres a W x H sprite on the footprint's width, level with its bottom vertex.
    @Test("a 2x3 cell is 160 points wide and centred on the footprint's width")
    func twoByThreeCellGeometry() {
        let cell = SpriteCell(footprint: 2, rows: 3, heightPx: 112)
        #expect(cell.widthPx == 160)
        let bottom = Projection.screen(SCNVector3(8, 0, 12), in: cell)
        #expect(abs(bottom.x - 64) < 0.001)
        #expect(abs(bottom.y) < 0.001)
        let left = Projection.screen(SCNVector3(0, 0, 12), in: cell)
        let right = Projection.screen(SCNVector3(8, 0, 0), in: cell)
        #expect(abs(left.x) < 0.001)
        #expect(abs(right.x - 160) < 0.001)
    }

    @Test("scenario: Rendering needs no network")
    func renderingNeedsNoNetwork() throws {
        let sources = RepoPaths.root.appendingPathComponent("Tools/IsoKit/Sources")
        let banned = ["URLSession", "import Network", "NSURLConnection", "CFNetwork"]
        let files = FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil)?
            .compactMap { $0 as? URL }
            .filter { $0.pathExtension == "swift" } ?? []
        #expect(!files.isEmpty)
        for file in files {
            let text = try String(contentsOf: file, encoding: .utf8)
            for word in banned {
                #expect(!text.contains(word), "\(file.lastPathComponent) mentions \(word)")
            }
        }
    }
}

enum RepoPaths {
    /// Tools/IsoKit/Tests/IsoKitCoreTests/<file> -> repository root.
    static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    static let catalog = root.appendingPathComponent("Resources/Sprites.style/catalog")
}
