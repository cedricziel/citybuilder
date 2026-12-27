import SceneKit
import Testing
@testable import IsoKitCore

/// A model that outlives its caller stays for the whole run: every recipe is built at startup, so the
/// tool then needs tens of gigabytes. None of these render, so they run in CI.
struct ModelMemoryTests {
    @Test("scenario: A built model is freed once the caller drops it", arguments: [Look.classic, .rich])
    func builtModelsAreFreed(look: Look) {
        let flag = MovingPart(name: "flag") { kit, _ in
            kit.block(SCNVector3(1, 2, 1), SCNVector3(2, 3, 2), .timber)
        }
        let house = Recipe(
            id: "building-test-shed",
            cell: SpriteCell(footprint: 1, heightPx: 64),
            operationalFrames: 1,
            moving: flag
        ) { kit, _ in
            kit.block(SCNVector3(0.5, 0, 0.5), SCNVector3(3.5, 2, 3.5), .plaster)
            kit.window(.south(wallZ: 3.5), along: 2, y: 1)
        }
        let builds: [(String, () -> SCNNode?)] = [
            ("finished", { house.build(stage: .finished, look: look) }),
            ("constructing", { house.build(stage: .constructing(0), look: look) }),
            ("unit", { house.unitModel(0, look: look) }),
            ("moving", { house.movingModel(0, look: look) }),
            ("lights", { house.lightsScene(variant: 0, look: look) })
        ]

        for (name, build) in builds {
            weak var model: SCNNode?
            var built = false
            autoreleasepool {
                let node = build()
                built = node != nil
                model = node
            }
            #expect(built, "\(name): nothing was built")
            #expect(model == nil, "\(name): the model is still alive")
        }
    }

    /// The tool fits and checks every recipe in turn, with no pool of its own. What one recipe leaves
    /// behind adds up over some two hundred. Runs in its own process, so other tests don't count.
    @Test("scenario: Fitting and checking twenty houses leaves little memory behind")
    func measuringDoesNotAccumulate() async {
        await #expect(processExitsWith: .success) {
            let house = Recipe(
                id: "building-house", cell: SpriteCell(footprint: 2, heightPx: 112), customStages: true
            ) { kit, stage in
                Recipes.housePeasant(kit, stage: Recipes.peasantStage(stage))
            }
            func measure() {
                let fitted = CellFit.fitted(CellFit.roomForShadow(house, look: .rich), look: .rich)
                _ = CellFit.problems(in: fitted, look: .rich) + RecipeRules.problems(in: fitted, look: .rich)
            }
            // Textures and SceneKit's own caches come with the first one.
            measure()
            let before = footprint()
            for _ in 0 ..< 20 {
                measure()
            }
            let grown = Int(footprint()) - Int(before)
            print("grown \(grown / 1_000_000) MB")
            #expect(grown < 300_000_000, "20 houses left \(grown / 1_000_000) MB behind")
        }
    }
}

/// The process's physical footprint, which counts swapped and compressed memory, as resident size does not.
private func footprint() -> UInt64 {
    var info = rusage_info_v2()
    _ = withUnsafeMutablePointer(to: &info) { pointer in
        pointer.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(getpid(), RUSAGE_INFO_V2, $0) }
    }
    return info.ri_phys_footprint
}
