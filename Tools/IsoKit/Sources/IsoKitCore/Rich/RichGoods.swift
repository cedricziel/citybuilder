// Statues, braziers, bales, baskets and drums where the classic look stands a plain cylinder or box.
import AppKit
import SceneKit

private let bronze = RGB(0.56, 0.40, 0.19)

extension Builder {
    /// The richer form of a standing prop a recipe adds, or nil where it has none.
    func richGoods(_ geometry: SCNGeometry, _ material: SCNMaterial) -> SCNGeometry? {
        guard let colour = material.diffuse.contents as? NSColor else { return nil }
        switch geometry {
        case let tube as SCNCylinder where colour == Civic.bronze && tube.radius >= 0.25:
            return tube.height >= 1.5 ? statue(Float(tube.height)) : brazier(Float(tube.radius), Float(tube.height))
        case let tube as SCNCylinder where colour == Events.wicker && tube.radius >= 0.3:
            return basket(Float(tube.radius), Float(tube.height))
        case let tube as SCNCylinder where colour == Trade.iron && tube.radius == 0.35 && tube.height == 1:
            return roasterDrum(Float(tube.radius), Float(tube.height))
        case let box as SCNBox where colour == Wool.fleece && box.height == 0.55:
            return bale([Float(box.width), Float(box.height), Float(box.length)])
        default:
            return nil
        }
    }

    /// Sand, roots and dry tufts round a palm, so its trunk stands on something where the plot has faded out.
    func palmFoot(at base: SCNVector3) {
        var rng = rng(base.x, base.z, 26)
        var mesh = Mesh()
        let foot = base.simd
        mesh.blob(foot, [0.55, 0.06, 0.55], Tone.earth.scaled(1.25), lumps: 0.35, seed: 1)
        for root in 0 ..< 6 {
            let angle = Float(root) * .pi / 3 + 0.3
            let out = SIMD3<Float>(cos(angle), 0, sin(angle))
            mesh.rod(foot + [0, 0.22, 0], foot + out * 0.34 + [0, 0.03, 0], Rod(radius: 0.08, tip: 0.02, sides: 5), Tone.board)
        }
        for index in 0 ..< 14 {
            let angle = Float(index) * 2.4, reach = 0.25 + 0.3 * Float(rng.next())
            let at = foot + SIMD3(cos(angle) * reach, 0.05, sin(angle) * reach)
            mesh.blob(at, [0.07, 0.07, 0.07], Tone.grass.varied(&rng, 0.3), lumps: 0.6, seed: UInt64(index + 2))
        }
        put(mesh, .earth)
    }

    /// A robed figure with one arm raised, facing the south front.
    private func statue(_ height: Float) -> SCNGeometry {
        var mesh = Mesh()
        let foot = -height / 2
        func at(_ across: Float, _ up: Float, _ depth: Float) -> SIMD3<Float> {
            [across, foot + up * height, depth]
        }
        func limb(_ from: SIMD3<Float>, _ to: SIMD3<Float>, _ radius: Float, _ tip: Float, _ shade: CGFloat = 1) {
            mesh.rod(from, to, Rod(radius: radius, tip: tip, sides: 9), bronze.scaled(shade))
        }
        limb(at(0, 0, 0), at(0, 0.06, 0), 0.36, 0.34, 0.7)
        limb(at(0, 0.05, 0), at(0, 0.5, 0), 0.31, 0.19)
        for fold in 0 ..< 7 {
            let angle = Float(fold) * 0.9
            let out = SIMD3<Float>(cos(angle), 0, sin(angle))
            limb(at(0, 0.06, 0) + out * 0.29, at(0, 0.48, 0) + out * 0.15, 0.04, 0.02, fold % 2 == 0 ? 1.3 : 0.75)
        }
        limb(at(0, 0.48, 0), at(0, 0.72, 0), 0.18, 0.25, 1.1)
        limb(at(-0.2, 0.71, 0), at(0.2, 0.71, 0), 0.09, 0.09, 1.1)
        limb(at(0.21, 0.7, 0), at(0.42, 0.84, 0.05), 0.075, 0.055)
        limb(at(0.42, 0.84, 0.05), at(0.44, 0.99, 0.08), 0.055, 0.04)
        limb(at(-0.21, 0.7, 0), at(-0.3, 0.52, 0.1), 0.075, 0.05, 0.9)
        limb(at(-0.14, 0.72, -0.08), at(-0.1, 0.22, -0.26), 0.11, 0.2, 0.8)
        mesh.blob(at(0, 0.84, 0), [0.14, 0.16, 0.14], bronze.scaled(1.2), lumps: 0, seed: 1)
        mesh.blob(at(0, 0.89, -0.02), [0.16, 0.09, 0.16], bronze.scaled(0.8), lumps: 0.25, seed: 2)
        return mesh.geometry(.stone)
    }

    /// A bronze bowl of embers on three legs, on a stone pedestal reaching down to the step below.
    private func brazier(_ radius: Float, _ height: Float) -> SCNGeometry {
        var rng = rng(CGFloat(radius), CGFloat(height), 20)
        var mesh = Mesh()
        let half = height / 2
        mesh.box(
            [-radius - 0.14, -half - 0.56, -radius - 0.14],
            [radius + 0.14, -half - 0.36, radius + 0.14],
            bevel: 0.03,
            Tone.ashlar.scaled(0.85)
        )
        mesh.box([-radius, -half - 0.4, -radius], [radius, -half + 0.08, radius], bevel: 0.035, Tone.ashlar)
        for leg in 0 ..< 3 {
            let angle = Float(leg) * 2 * .pi / 3 + 0.5
            let out = SIMD3<Float>(cos(angle), 0, sin(angle))
            mesh.rod(
                out * radius * 0.8 + [0, -half + 0.08, 0],
                out * radius * 0.45 + [0, half - 0.28, 0],
                Rod(radius: 0.055, sides: 5),
                bronze.scaled(0.8)
            )
        }
        mesh.rod([0, half - 0.32, 0], [0, half - 0.04, 0], Rod(radius: radius * 0.45, tip: radius * 1.15, sides: 16), bronze)
        mesh.rod(
            [0, half - 0.05, 0],
            [0, half + 0.03, 0],
            Rod(radius: radius * 1.22, sides: 16, cap: Tone.beam.scaled(0.5)),
            bronze.scaled(1.3)
        )
        for index in 0 ..< 7 {
            let angle = Float(index) * 2.4, reach = radius * 0.6 * (Float(index) / 7).squareRoot()
            let spot = SIMD3<Float>(cos(angle) * reach, half + 0.08, sin(angle) * reach)
            let tone = index % 2 == 0 ? RGB(0.98, 0.55, 0.12) : RGB(1.0, 0.78, 0.25)
            mesh.blob(spot, [0.09, 0.11 + 0.08 * Float(rng.next()), 0.09], tone, lumps: 0.35, seed: UInt64(index))
        }
        return mesh.geometry(.stone)
    }

    /// Woven withies under a rolled rim, heaped with cut herbs.
    private func basket(_ radius: Float, _ height: Float) -> SCNGeometry {
        var rng = rng(CGFloat(radius), CGFloat(height), 22)
        var mesh = Mesh()
        let half = height / 2, tone = RGB(0.56, 0.40, 0.22)
        mesh.rod([0, -half, 0], [0, half - 0.05, 0], Rod(radius: radius * 0.72, tip: radius * 0.94, sides: 16), tone.scaled(0.5))
        let stakes = 16
        for row in 0 ..< 5 {
            let low = -half + 0.04 + Float(row) * (height - 0.08) / 4
            let reach = radius * (0.77 + 0.23 * Float(row) / 4)
            for index in 0 ..< stakes where (index + row) % 2 == 0 {
                let from = Float(index) / Float(stakes) * 2 * .pi, to = Float(index + 1) / Float(stakes) * 2 * .pi
                mesh.rod(
                    [cos(from) * reach, low, sin(from) * reach],
                    [cos(to) * reach, low, sin(to) * reach],
                    Rod(radius: 0.035, sides: 5),
                    tone.varied(&rng, 0.25)
                )
            }
        }
        for index in 0 ..< stakes {
            let from = Float(index) / Float(stakes) * 2 * .pi, to = Float(index + 1) / Float(stakes) * 2 * .pi
            mesh.rod(
                [cos(from) * radius, half, sin(from) * radius],
                [cos(to) * radius, half, sin(to) * radius],
                Rod(radius: 0.05, sides: 6),
                tone.scaled(1.2)
            )
        }
        for index in 0 ..< 26 {
            let angle = Float(index) * 2.4, reach = radius * 0.8 * (Float(index) / 26).squareRoot()
            let spot = SIMD3<Float>(cos(angle) * reach, half + 0.07 * (1 - reach / radius), sin(angle) * reach)
            let green = index % 4 != 0
            mesh.blob(
                spot,
                [0.09, 0.05, 0.09],
                (green ? RGB(0.30, 0.40, 0.16) : RGB(Events.lavender)).varied(&rng, 0.3),
                lumps: 0.45,
                seed: UInt64(index)
            )
        }
        return mesh.geometry(.straw)
    }

    /// A riveted roasting drum between two end plates, with a crank. It lies along the cylinder's own
    /// axis, as the recipe tips it over.
    private func roasterDrum(_ radius: Float, _ height: Float) -> SCNGeometry {
        var mesh = Mesh()
        let half = height / 2, tone = RGB(0.27, 0.27, 0.29)
        mesh.rod([0, -half, 0], [0, half, 0], Rod(radius: radius * 0.9, sides: 18), tone)
        for level in [-half, -half / 3, half / 3, half] {
            mesh.rod(
                [0, level - 0.04, 0],
                [0, level + 0.04, 0],
                Rod(radius: radius, sides: 18, cap: tone.scaled(0.8)),
                RGB(0.45, 0.33, 0.20)
            )
            for rivet in 0 ..< 10 {
                let angle = Float(rivet) * .pi / 5
                mesh.blob(
                    [cos(angle) * radius, level, sin(angle) * radius],
                    [0.028, 0.028, 0.028],
                    Tone.pale,
                    lumps: 0,
                    seed: UInt64(rivet)
                )
            }
        }
        for end in [-half - 0.04, half + 0.04] {
            mesh.rod([-radius * 0.7, end, 0], [radius * 0.7, end, 0], Rod(radius: 0.03, sides: 5), tone.scaled(1.6))
            mesh.rod([0, end, -radius * 0.7], [0, end, radius * 0.7], Rod(radius: 0.03, sides: 5), tone.scaled(1.6))
        }
        // The axle and its wooden crank.
        mesh.rod([0, -half - 0.2, 0], [0, half + 0.2, 0], Rod(radius: 0.045, sides: 6), Tone.iron)
        mesh.rod([0, -half - 0.18, 0], [0.24, -half - 0.18, 0], Rod(radius: 0.035, sides: 5), Tone.iron)
        mesh.rod([0.24, -half - 0.18, 0], [0.24, -half - 0.36, 0], Rod(radius: 0.05, sides: 7), Tone.board)
        return mesh.geometry(.metal)
    }

    /// A pressed fleece tied with two cords, bulging between them.
    private func bale(_ size: SIMD3<Float>) -> SCNGeometry {
        var rng = rng(CGFloat(size.x), CGFloat(size.y), 24)
        var mesh = Mesh()
        let half = size / 2, fleece = RGB(Wool.fleece).scaled(0.9)
        mesh.box(-half * 0.8, half * 0.8, bevel: 0.14, fleece.scaled(0.8))
        for index in 0 ..< 60 {
            var spot = SIMD3(Float(rng.jitter(1)), Float(rng.jitter(1)), Float(rng.jitter(1)))
            spot /= max(abs(spot.x), abs(spot.y), abs(spot.z), 0.001)
            mesh.blob(spot * half * 0.78, [0.11, 0.09, 0.11], fleece.varied(&rng, 0.18), lumps: 0.4, seed: UInt64(index))
        }
        for across in [-half.x * 0.45, half.x * 0.45] {
            let high = half.y + 0.015, deep = half.z + 0.015
            let loop: [SIMD3<Float>] = [[across, -high, deep], [across, high, deep], [across, high, -deep], [across, -high, -deep]]
            for index in 0 ..< 4 {
                mesh.rod(loop[index], loop[(index + 1) % 4], Rod(radius: 0.028, sides: 5), Tone.beam)
            }
        }
        return mesh.geometry(.cloth)
    }
}
