// Prototype for task 3.1: the peasant house in three looks, for review. Not in `Recipes.all`, so nothing
// ships them; `isokit render --only` draws them. The plan is in the change's design.md (D7).
import AppKit
import SceneKit

public extension Recipes {
    static let houseLookPrototypes: [Recipe] = (0 ..< 3).map { variant in
        CellFit.fitted(
            Recipe(
                id: "building-house-v\(variant)",
                entry: "building-house",
                cell: SpriteCell(footprint: 2, heightPx: 112),
                constructionFrames: 0
            ) { kit, _ in
                housePeasant(kit, stage: 3, shutters: HouseLook.shutters[variant])
                kit.dressPeasantHouse(variant)
            },
            look: .rich
        )
    }
}

enum HouseLook {
    static let shutters = [
        Palette.shutterGreen,
        NSColor(red: 0.26, green: 0.36, blue: 0.46, alpha: 1),
        NSColor(red: 0.50, green: 0.24, blue: 0.16, alpha: 1)
    ]
    static let blossoms = [RGB(0.78, 0.20, 0.24), RGB(0.92, 0.82, 0.62), RGB(0.72, 0.36, 0.58)]
}

extension Builder {
    /// Positions follow `housePeasant`: walls end at x 6.6 and z 6.0.
    func dressPeasantHouse(_ variant: Int) {
        guard look == .rich else { return }
        let south = Face.south(wallZ: 6.0), east = Face.east(wallX: 6.6), rose = HouseLook.blossoms[variant]
        switch variant {
        case 0:
            climber(east, along: 5.8, width: 0.5, height: 3.1, blossom: rose)
            flowerBox(south, along: 4.0, y: 1.75, rose)
            flowerBox(south, along: 5.73, y: 1.75, rose)
            hen(at: SCNVector3(2.2, 0, 7.0), facing: 0.6, RGB(0.70, 0.42, 0.22))
            hen(at: SCNVector3(2.9, 0, 7.2), facing: 2.6, RGB(0.90, 0.86, 0.78))
            bush(at: SCNVector3(7.2, 0, 6.6), size: 0.8, rose)
        case 1:
            washing(
                from: SCNVector3(7.3, 0, 5.9), to: SCNVector3(7.3, 0, 2.2),
                [RGB(0.90, 0.88, 0.82), RGB(0.55, 0.62, 0.72), RGB(0.86, 0.82, 0.72), RGB(0.66, 0.36, 0.28)]
            )
            sacks(at: SCNVector3(2.9, 0, 6.45), count: 4)
            flowerBox(south, along: 5.73, y: 1.75, rose)
            bush(at: SCNVector3(0.9, 0, 6.9), size: 0.6, pot: Tone.brick)
        default:
            climber(south, along: 4.85, width: 0.7, height: 2.7)
            bench(at: SCNVector3(3.9, 0, 6.35), length: 1.3)
            bush(at: SCNVector3(7.2, 0, 5.2), size: 0.9)
            bush(at: SCNVector3(7.3, 0, 6.5), size: 0.65, rose)
            hen(at: SCNVector3(1.4, 0, 7.0), facing: 5.2, RGB(0.32, 0.26, 0.22))
        }
    }
}
