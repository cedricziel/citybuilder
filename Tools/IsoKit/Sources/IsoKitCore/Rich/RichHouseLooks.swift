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
            washing(from: SCNVector3(7.3, 0, 5.9), to: SCNVector3(7.3, 0, 2.2))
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

    func hen(at foot: SCNVector3, facing: Float, _ colour: RGB) {
        var body = Mesh(), legs = Mesh()
        let base = foot.simd, ahead = SIMD3(cos(facing), 0, sin(facing))
        body.blob(base + [0, 0.2, 0], [0.15, 0.12, 0.15], colour, lumps: 0.05, seed: 2)
        body.blob(base + ahead * 0.13 + [0, 0.33, 0], [0.055, 0.075, 0.055], colour, lumps: 0.02, seed: 2)
        body.tri(
            [base - ahead * 0.1 + [0, 0.24, 0], base - ahead * 0.26 + [0, 0.38, 0.03], base - ahead * 0.18 + [0, 0.2, 0]],
            Mesh.linear(colour.scaled(0.6))
        )
        body.blob(base + ahead * 0.14 + [0, 0.41, 0], [0.03, 0.035, 0.02], RGB(0.75, 0.12, 0.08), lumps: 0, seed: 2)
        for side in [Float(-0.04), 0.04] {
            legs.rod(base + [side, 0, side], base + [side, 0.12, side], Rod(radius: 0.012, sides: 4), RGB(0.7, 0.5, 0.2))
        }
        put(body, .cloth)
        put(legs, .wood)
    }

    /// Washing on a line between two poles.
    func washing(from start: SCNVector3, to end: SCNVector3) {
        var rng = rng(start.x, 2, end.z)
        var wood = Mesh(), cloth = Mesh()
        for foot in [start, end] {
            wood.rod(foot.simd, foot.simd + [0, 1.75, 0], Rod(radius: 0.05, sides: 6), Tone.board.scaled(0.7))
        }
        let run = (end - start).simd
        func line(_ part: Float) -> SIMD3<Float> {
            start.simd + run * part + [0, 1.68 - 0.55 * part * (1 - part), 0]
        }
        for index in 0 ..< 12 {
            wood.rod(line(Float(index) / 12), line(Float(index + 1) / 12), Rod(radius: 0.012, sides: 4), Tone.pale)
        }
        let linen = [RGB(0.90, 0.88, 0.82), RGB(0.55, 0.62, 0.72), RGB(0.86, 0.82, 0.72), RGB(0.66, 0.36, 0.28)]
        let out = simd_normalize(simd_cross(run, [0, 1, 0]))
        var at: Float = 0.08
        for piece in 0 ..< 5 where at < 0.86 {
            let wide = 0.10 + 0.07 * Float(rng.next()), drop = 0.5 + 0.35 * Float(rng.next())
            let colour = Mesh.linear(linen[piece % linen.count].varied(&rng, 0.1))
            for column in 0 ..< 5 {
                let near = at + wide * Float(column) / 5, far = at + wide * Float(column + 1) / 5
                let ripple = out * 0.05 * sin(Float(column) * 1.7), next = out * 0.05 * sin(Float(column + 1) * 1.7)
                cloth.quad(
                    [line(near) - [0, drop, 0] + ripple, line(far) - [0, drop, 0] + next, line(far), line(near)], colour
                )
            }
            at += wide + 0.035
        }
        put(wood, .wood)
        put(cloth, .cloth)
    }
}
