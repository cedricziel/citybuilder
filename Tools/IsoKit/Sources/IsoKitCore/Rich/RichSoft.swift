// Cloth, sacks, flower spikes and tiled porch roofs where the classic look paints a flat slab, a plain
// cylinder or a smooth oval.
import AppKit
import SceneKit

extension Builder {
    /// The richer form of a soft thing a recipe adds, or nil where it has none.
    func richSoft(_ geometry: SCNGeometry, _ material: SCNMaterial) -> SCNGeometry? {
        guard let colour = material.diffuse.contents as? NSColor else { return nil }
        switch geometry {
        case let box as SCNBox where colour == Trade.awning && box.height <= 0.1 && box.width >= 1:
            return awningCloth(Float(box.width), Float(box.length))
        case let box as SCNBox where [Wool.madder, Wool.weld, Wool.woad].contains(colour) && box.height >= 0.8:
            return drape(Float(box.width), Float(box.height), Float(box.length), RGB(colour))
        case let tube as SCNCylinder where colour == Trade.flour:
            return sack(Float(tube.radius), Float(tube.height))
        case let ball as SCNSphere where colour == Events.lavender:
            return flowerSpikes(Float(ball.radius))
        default:
            return nil
        }
    }

    /// Striped canvas that sags between its ends, with a scalloped hem along the lower one.
    private func awningCloth(_ width: Float, _ length: Float) -> SCNGeometry {
        var mesh = Mesh()
        // It slopes along its shorter side, so the stripes run that way.
        let slopesX = width < length, run = slopesX ? width : length, wide = slopesX ? length : width
        let stripes = max(4, Int(wide / 0.26)) | 1, rows = 6
        func point(_ across: Float, _ down: Float, _ drop: Float = 0) -> SIMD3<Float> {
            let sag = 0.07 * sin(down * .pi) * (0.6 + 0.4 * abs(sin(across * .pi * 3)))
            let flat = SIMD2((across - 0.5) * wide, (down - 0.5) * run)
            return slopesX ? [flat.y, 0.04 - sag - drop, flat.x] : [flat.x, 0.04 - sag - drop, flat.y]
        }
        for stripe in 0 ..< stripes {
            let from = Float(stripe) / Float(stripes), to = Float(stripe + 1) / Float(stripes)
            let tone = Mesh.linear(stripe % 2 == 0 ? RGB(Trade.awning).scaled(0.95) : RGB(0.88, 0.82, 0.68))
            for row in 0 ..< rows {
                let high = Float(row) / Float(rows), low = Float(row + 1) / Float(rows)
                mesh.quad([point(from, low), point(to, low), point(to, high), point(from, high)], tone, normal: [0, 1, 0])
            }
            let out: SIMD3<Float> = slopesX ? [1, 0.3, 0] : [0, 0.3, 1]
            let dip = (point(from, 1, 0.22) + point(to, 1, 0.22)) / 2
            mesh.quad([point(from, 1, 0.13), dip, point(to, 1), point(from, 1)], tone, normal: simd_normalize(out))
            mesh.tri([dip, point(to, 1, 0.13), point(to, 1)], tone, normal: simd_normalize(out))
        }
        return mesh.geometry(.cloth)
    }

    /// A length of dyed cloth over a line: folds, a ragged hem and two pegs.
    private func drape(_ width: Float, _ height: Float, _ length: Float, _ tone: RGB) -> SCNGeometry {
        var rng = rng(CGFloat(width), CGFloat(length), CGFloat(tone.red * 10))
        var mesh = Mesh()
        let alongX = width > length, wide = max(width, length), half = height / 2
        let columns = 10, rows = 6
        func spot(_ across: Float, _ rise: Float, _ depth: Float) -> SIMD3<Float> {
            alongX ? [across, rise, depth] : [depth, rise, across]
        }
        func cloth(_ column: Int, _ row: Int) -> SIMD3<Float> {
            let across = Float(column) / Float(columns), down = Float(row) / Float(rows)
            let fold = sin(across * .pi * 5) * 0.06 * (0.3 + down)
            let hem = row == rows ? 0.05 * sin(across * .pi * 3 + Float(tone.red) * 9) : 0
            let sag = 0.07 * sin(across * .pi) * (1 - down)
            return spot((across - 0.5) * wide * (1 - 0.06 * down), half - down * height - sag + hem, fold)
        }
        for column in 0 ..< columns {
            let shade = tone.scaled(column % 2 == 0 ? 1.08 : 0.86).varied(&rng, 0.08)
            for row in 0 ..< rows {
                mesh.quad(
                    [cloth(column, row + 1), cloth(column + 1, row + 1), cloth(column + 1, row), cloth(column, row)],
                    Mesh.linear(shade)
                )
            }
        }
        let cord = Rod(radius: 0.016, sides: 4)
        mesh.rod(spot(-wide * 0.62, half + 0.03, 0), spot(wide * 0.62, half + 0.03, 0), cord, Tone.board)
        for side in [Float(-0.3), 0.3] {
            mesh.box(spot(side * wide, half - 0.09, -0.04) - 0.025, spot(side * wide, half + 0.03, 0.06) + 0.025, bevel: 0.01, Tone.pale)
        }
        return mesh.geometry(.cloth)
    }

    /// A tied burlap sack, fat at the foot.
    private func sack(_ radius: Float, _ height: Float) -> SCNGeometry {
        var rng = rng(CGFloat(radius), CGFloat(height), 16)
        var mesh = Mesh()
        let tone = RGB(0.72, 0.61, 0.42), half = height / 2
        // Levels up the sack: how high, and how wide.
        let profile: [SIMD2<Float>] = [[0, 0.92], [0.12, 1.12], [0.4, 1.1], [0.62, 0.86], [0.76, 0.34], [0.86, 0.28], [1, 0.52]]
        for index in 1 ..< profile.count {
            let low = profile[index - 1], high = profile[index]
            mesh.rod(
                [0, -half + low.x * height, 0], [0, -half + high.x * height, 0],
                Rod(radius: radius * low.y, tip: radius * high.y, sides: 11), tone.varied(&rng, 0.1)
            )
        }
        mesh.rod([0, -half + 0.77 * height, 0], [0, -half + 0.84 * height, 0], Rod(radius: radius * 0.4, sides: 9), Tone.beam)
        mesh.blob([0, half - 0.02, 0], [radius * 0.45, 0.05, radius * 0.45], tone.scaled(1.1), lumps: 0.35, seed: 3)
        mesh.blob([0, -half + 0.02, 0], [radius, 0.03, radius], tone.scaled(0.7), lumps: 0.1, seed: 4)
        return mesh.geometry(.cloth)
    }

    /// Stems with beads of bloom. The recipe stretches the ball into a tall oval, so beads start flat.
    private func flowerSpikes(_ radius: Float) -> SCNGeometry {
        var rng = rng(CGFloat(radius), 2, 18)
        var mesh = Mesh()
        let bloom = RGB(Events.lavender), stem = RGB(0.30, 0.40, 0.18)
        for spike in 0 ..< 9 {
            let angle = Float(spike) * 2.4, reach = radius * 0.95 * (Float(spike) / 9).squareRoot()
            let foot = SIMD3(cos(angle) * reach * 0.4, -radius, sin(angle) * reach * 0.4)
            let tip = SIMD3(cos(angle) * reach, radius * (0.5 + 0.5 * Float(rng.next())), sin(angle) * reach)
            mesh.rod(foot, tip, Rod(radius: 0.008, sides: 4), stem)
            for bead in 0 ..< 5 {
                let at = tip + (foot - tip) * Float(bead) * 0.11
                let size = 0.026 + 0.006 * Float(bead)
                mesh.blob(at, [size, size * 0.6, size], bloom.varied(&rng, 0.3), lumps: 0.3, seed: UInt64(spike * 8 + bead))
            }
        }
        return mesh.geometry(.leaf)
    }

    /// A flat tiled slab (a porch or colonnade roof) as rows of tiles with rounded ends at its edges.
    func tiledSlab(_ lo: SCNVector3, _ hi: SCNVector3, under node: SCNNode) {
        var rng = rng(lo.x, hi.y, hi.z)
        var mesh = Mesh()
        let low = lo.simd, high = hi.simd
        mesh.box(low, high - [0, 0.05, 0], bevel: 0.02, Tone.tile.scaled(0.6))
        // The long side runs along the eave; tiles lie across the short one.
        let alongX = high.x - low.x > high.z - low.z
        let eave = alongX ? high.x - low.x : high.z - low.z, run = alongX ? high.z - low.z : high.x - low.x
        let columns = max(2, Int(eave / 0.2)), rows = max(2, Int(run / 0.3))
        for column in 0 ..< columns {
            let from = Float(column) / Float(columns) * eave, to = from + eave / Float(columns)
            for row in 0 ..< rows {
                let near = Float(row) / Float(rows) * run, far = near + run / Float(rows)
                let corner: SIMD3<Float> = alongX ? [from + 0.012, -0.06, near + 0.008] : [near + 0.008, -0.06, from + 0.012]
                let other: SIMD3<Float> = alongX ? [to - 0.012, 0.01, far - 0.008] : [far - 0.008, 0.01, to - 0.012]
                let base = SIMD3<Float>(low.x, high.y, low.z)
                mesh.box(base + corner, base + other, bevel: 0.025, Tone.tile.scaled(1.1).varied(&rng, 0.3))
            }
            let middle = (from + to) / 2
            let end: SIMD3<Float> = alongX ? [low.x + middle, high.y - 0.03, high.z] : [high.x, high.y - 0.03, low.z + middle]
            let out: SIMD3<Float> = alongX ? [0, 0, 0.06] : [0.06, 0, 0]
            mesh.rod(end - out, end + out, Rod(radius: 0.055, sides: 7, cap: Tone.tile.scaled(0.7)), Tone.tile.varied(&rng, 0.2))
        }
        put(mesh, .tile, under: node)
    }
}
