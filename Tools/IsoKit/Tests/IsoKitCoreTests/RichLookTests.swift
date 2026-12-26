import SceneKit
import Testing
@testable import IsoKitCore

/// The richer look (change `raise-building-detail`). None of these render, so they run in CI.
struct RichLookTests {
    private func materials(_ root: SCNNode) -> [SCNMaterial] {
        var found: [SCNMaterial] = []
        root.enumerateHierarchy { node, _ in found += node.geometry?.materials ?? [] }
        return found
    }

    private func isRich(_ material: SCNMaterial) -> Bool {
        material.name?.hasPrefix(Finish.namePrefix + Skin.namePrefix) == true
    }

    @Test("scenario: The richer look ships switched off")
    func richLookShipsSwitchedOff() {
        #expect(Look.shipped == .classic)
        for recipe in Recipes.all {
            #expect(!materials(recipe.build(stage: .finished)).contains(where: isRich), "\(recipe.id)")
        }
    }

    @Test("scenario: The same recipes build richer parts")
    func sameRecipesBuildRicherParts() throws {
        let house = try #require(Recipes.all.first { $0.id == "building-house" })
        #expect(materials(house.build(stage: .finished, look: .rich)).contains(where: isRich))
    }

    /// A sample with every kind of part: building all recipes in this look takes minutes in a debug
    /// build. `make sprites-check-rich` checks them all.
    private static let sample = [
        "building-house", "building-warehouse", "building-brewery", "building-mine", "building-windmill",
        "building-grain-farm", "building-library-east-asian", "building-town-center"
    ]

    @Test("scenario: Every recipe passes the rules and fits its cell in the richer look", arguments: sample)
    func recipePassesInTheRichLook(id: String) throws {
        let recipe = try #require(Recipes.all.first { $0.id == id })
        let problems = RecipeRules.problems(in: recipe, look: .rich)
            + CellFit.problems(in: CellFit.fitted(recipe, look: .rich), look: .rich)
        #expect(problems.isEmpty, "\(problems)")
    }

    /// The pieces of cloth each build had before it was dressed: awnings, sacking and the like.
    @Test("every town center and market carries dressing of its own", arguments: [
        ("building-town-center", 3), ("building-town-center-east-asian", 28),
        ("building-town-center-mediterranean", 0), ("building-town-center-middle-eastern", 2),
        ("building-marketplace", 10), ("building-marketplace-east-asian", 19),
        ("building-marketplace-mediterranean", 10), ("building-marketplace-middle-eastern", 10)
    ])
    func publicBuildingsAreDressed(id: String, bare: Int) throws {
        let recipe = try #require(Recipes.all.first { $0.id == id })
        let cloth = Finish.namePrefix + Skin.namePrefix + Skin.cloth.rawValue
        let pieces = materials(recipe.build(stage: .finished, look: .rich)).filter { $0.name == cloth }.count
        #expect(pieces >= bare + 5, "\(pieces) pieces of cloth")
        let problems = RecipeRules.problems(in: recipe, look: .rich)
            + CellFit.problems(in: CellFit.fitted(recipe, look: .rich), look: .rich)
        #expect(problems.isEmpty, "\(problems)")
    }

    @Test("the house look prototypes differ, fit, and add no window pane")
    func houseLooksDifferAndKeepThePanes() throws {
        let looks = Recipes.houseLookPrototypes
        #expect(Set(looks.map(\.id)).count == 3)
        #expect(Recipes.all.allSatisfy { !looks.map(\.id).contains($0.id) })
        let base = try #require(Recipes.all.first { $0.id == "building-house" })
        let panes = materials(base.build(stage: .finished, look: .rich)).filter(Finish.isPane).count
        var builds: Set<Int> = []
        for recipe in looks {
            let used = materials(recipe.build(stage: .finished, look: .rich))
            #expect(used.filter(Finish.isPane).count == panes, "\(recipe.id)")
            #expect(CellFit.problems(in: recipe, look: .rich).isEmpty, "\(CellFit.problems(in: recipe, look: .rich))")
            builds.insert(CellFit.corners(of: recipe.build(stage: .finished, look: .rich), exact: true).count)
        }
        #expect(builds.count == 3)
    }

    @Test("scenario: Night lights keep their panes in the richer look")
    func richLookKeepsThePanes() {
        for recipe in Recipes.all where Recipes.lit.contains(recipe.id) {
            let classic = materials(recipe.build(stage: .finished, look: .classic)).filter(Finish.isPane).count
            let rich = materials(recipe.build(stage: .finished, look: .rich)).filter(Finish.isPane).count
            #expect(classic == rich, "\(recipe.id): \(classic) panes, \(rich) rich")
        }
    }

    /// Anything a recipe puts on a wall (a door at 1 cm, a painted opening at 2 cm) stays in front of it.
    @Test("scenario: Wall relief stays behind the wall face", arguments: ["rubble", "ashlar", "brick", "planks"])
    func wallReliefStaysBehindTheFace(name: String) throws {
        let finish = try #require([Finish.rubble, .ashlar, .brick, .planks].first { name == "\($0)" })
        let kit = Builder(look: .rich)
        kit.block(SCNVector3(1, 0, 1), SCNVector3(5, 3, 4), finish)
        let bounds = CellFit.worldBounds(of: kit.root)
        #expect(bounds.max.x <= 5.005 && bounds.max.z <= 4.005, "\(bounds.max.x), \(bounds.max.z)")
    }

    /// Huts have their eaves right above the door: a taller door case pokes out through the roof.
    @Test("scenario: A door case stays within the classic one")
    func doorCaseStaysUnderTheEaves() {
        let kit = Builder(look: .rich)
        kit.door(Face.south(wallZ: 4), along: 3, base: 0.25)
        let top = CellFit.worldBounds(of: kit.root).max.y
        #expect(top <= 0.25 + 2.0 + 0.055, "\(top)")
    }

    @Test("trees and bushes are leaves, not smooth shapes, in the richer look")
    func greenShapesAreLeaves() {
        let kit = Builder(look: .rich)
        kit.sapling(at: SCNVector3(4, 0, 4))
        #expect(!kit.root.childNodes.contains { $0.geometry is SCNCone })
    }

    @Test("a flame keeps its own self-lit finish in the richer look")
    func flamesStayFlames() {
        let kit = Builder(look: .rich)
        let box = kit.block(SCNVector3(1, 0, 1), SCNVector3(2, 1, 2), .flame(.orange))
        #expect(box.geometry?.materials.allSatisfy(Finish.isFlame) == true)
    }

    @Test("outcrops are broken rock, not smooth boxes, in the richer look")
    func outcropsAreRough() {
        let kit = Builder(look: .rich)
        let node = kit.add(SCNBox(width: 3, height: 2, length: 2, chamferRadius: 0.15), Finish.rock.material(), at: SCNVector3(4, 1, 4))
        #expect(!(node.geometry is SCNBox))
    }

    @Test("an arched window gets a stone surround and keeps its two panes")
    func archedWindowIsBuilt() {
        let kit = Builder(look: .rich)
        kit.archDoor(Face.south(wallZ: 4), along: 2, width: 0.8, height: 1.6, base: 1, finish: .glass)
        let used = materials(kit.root)
        #expect(used.filter(Finish.isPane).count == 2)
        #expect(used.contains { $0.name == Finish.namePrefix + "rich-stone" })
    }

    @Test("a glass band is framed and keeps its one pane")
    func glassBandIsFramed() {
        let kit = Builder(look: .rich)
        kit.onFace(Face.east(wallX: 4), FaceRect(along: 2, y: 2, width: 3, height: 1.1), depth: 0.06, finish: .glazing)
        let used = materials(kit.root)
        #expect(used.filter(Finish.isPane).count == 1)
        #expect(used.contains { $0.name?.hasPrefix(Finish.namePrefix + "rich-") == true })
    }

    @Test("domes and heaps are built of pieces, not one smooth solid")
    func domesAndHeapsAreBuilt() {
        let kit = Builder(look: .rich)
        let dome = kit.add(SCNSphere(radius: 1.3), Finish.plasterPale.material(), at: SCNVector3(2, 2, 2))
        let heap = kit.add(
            SCNCone(topRadius: 0.1, bottomRadius: 1, height: 0.8), Finish.rubble.material(), at: SCNVector3(5, 0.4, 2)
        )
        let lamp = kit.add(SCNSphere(radius: 0.2), Finish.rubble.material(), at: SCNVector3(1, 1, 1))
        #expect(!(dome.geometry is SCNSphere) && !(heap.geometry is SCNCone))
        #expect(lamp.geometry is SCNSphere)
    }

    @Test("sacks and awnings are cloth, not plain cylinders and slabs")
    func sacksAndAwningsAreCloth() {
        let kit = Builder(look: .rich)
        let sack = kit.add(
            SCNCylinder(radius: 0.3, height: 0.7), Finish.paint(Trade.flour).material(), at: SCNVector3(1, 0.35, 1)
        )
        kit.awning(at: SCNVector3(3, 2, 3), width: 1.8)
        #expect(!(sack.geometry is SCNCylinder))
        #expect(!kit.root.childNodes.contains { $0.geometry is SCNBox })
    }

    @Test("statues, braziers, bales and baskets are built, not plain solids")
    func goodsAreBuilt() {
        let kit = Builder(look: .rich)
        let statue = kit.add(
            SCNCylinder(radius: 0.28, height: 1.8), Finish.paint(Civic.bronze).material(), at: SCNVector3(2, 2, 2)
        )
        let basket = kit.add(
            SCNCylinder(radius: 0.38, height: 0.42), Finish.paint(Events.wicker).material(), at: SCNVector3(4, 0.2, 2)
        )
        kit.woolBale(at: SCNVector3(6, 0, 2))
        #expect(!(statue.geometry is SCNCylinder) && !(basket.geometry is SCNCylinder))
        #expect(!kit.root.childNodes.contains { $0.geometry is SCNBox })
    }

    @Test("the ship is a planked hull and a bellied sail, and fits its cell in every facing")
    func shipsAreBuilt() {
        for recipe in Recipes.all where recipe.id.hasPrefix("ship-") {
            var boxes = 0
            recipe.unitModel(0, look: .rich).enumerateHierarchy { node, _ in
                if node.geometry is SCNBox { boxes += 1 }
            }
            #expect(boxes == 0, "\(recipe.id)")
            #expect(CellFit.problems(in: recipe, look: .rich) == [])
        }
    }

    @Test("people and animals are rounded and take no world grain, which would crawl as they walk")
    func figuresDoNotCrawl() {
        let kit = Builder(look: .rich)
        kit.figure(Recipes.storybook, phase: 0.25)
        kit.beast(.cow, .walk(0.25))
        var skins: Set<String> = []
        kit.root.enumerateHierarchy { node, _ in
            if let name = node.geometry?.firstMaterial?.name { skins.insert(name) }
        }
        #expect(skins == [Finish.namePrefix + Skin.namePrefix + Skin.figure.rawValue])
    }
}
