// Plots and paving: soil that thins into the game's own grass, cobbles that crumble at the edge, and the
// tufts and pebbles on a yard.
import AppKit
import SceneKit

extension Builder {
    /// The plot under a footprint. Unlike the classic slab it does not overhang: its edge is soft.
    func richPlot(width: CGFloat, depth: CGFloat, _ finish: Finish) {
        paving(SCNVector3(0, -0.02, 0), SCNVector3(width, 0.01, depth), finish)
        if case .yard = finish { scatter(width: width, depth: depth) }
    }

    func paving(_ lo: SCNVector3, _ hi: SCNVector3, _ finish: Finish, under node: SCNNode? = nil) {
        let (tone, skin) = finish.relief
        switch finish {
        case .cobbles: cobbles(lo, hi, tone, under: node)
        case .yard: soil(lo, hi, Tone.earth, fade: 0.8, under: node)
        case .paint: soil(lo, hi, tone, fade: 0.22, under: node)
        case .planks, .wood: decking(lo, hi, tone, under: node)
        case .ashlar: flags(lo, hi, tone, under: node)
        default:
            var mesh = Mesh()
            mesh.box(lo.simd, hi.simd, bevel: 0.02, tone)
            put(mesh, skin, under: node)
        }
    }

    private func cobbles(_ lo: SCNVector3, _ hi: SCNVector3, _ tone: RGB, under node: SCNNode?) {
        var rng = rng(lo.x, hi.y, lo.z)
        soil(lo, hi, Tone.mortar.scaled(0.9), fade: 0.35, under: node)
        var mesh = Mesh()
        var row = Float(lo.z) + 0.05
        while row < Float(hi.z) - 0.1 {
            var at = Float(lo.x) + Float(rng.next()) * 0.15
            let deep = 0.17 + Float(rng.next()) * 0.05
            while at < Float(hi.x) - 0.1 {
                let wide = 0.17 + Float(rng.next()) * 0.14
                // The edge crumbles: stones go missing towards it.
                let edge = min(at - Float(lo.x), Float(hi.x) - at, row - Float(lo.z), Float(hi.z) - row)
                if edge > 0.55 || Float(rng.next()) < 0.35 + edge {
                    let shape = Slab(
                        across: span(at, at + wide - 0.022), rise: span(row, row + deep - 0.02),
                        depth: -0.03 ... (0.018 + Float(rng.next()) * 0.016), bevel: 0.035
                    )
                    mesh.slab(.ground(hi.y), shape, tone.varied(&rng, 0.34))
                }
                at += wide
            }
            row += deep
        }
        put(mesh, .stone, under: node)
    }

    private func decking(_ lo: SCNVector3, _ hi: SCNVector3, _ tone: RGB, under node: SCNNode?) {
        var rng = rng(lo.x, hi.y, lo.z)
        var mesh = Mesh()
        var at = Float(lo.x)
        while at < Float(hi.x) - 0.02 {
            let next = min(Float(hi.x), at + 0.2 + 0.06 * Float(rng.next()))
            let shape = Slab(
                across: span(at + 0.008, next - 0.008), rise: span(Float(lo.z), Float(hi.z)),
                depth: span(Float(lo.y - hi.y), Float(rng.next()) * 0.015), bevel: 0.012, seed: Float(rng.next()) * 30
            )
            mesh.slab(.ground(hi.y), shape, tone.varied(&rng, 0.3))
            at = next
        }
        put(mesh, .wood, under: node)
    }

    private func flags(_ lo: SCNVector3, _ hi: SCNVector3, _ tone: RGB, under node: SCNNode?) {
        var rng = rng(lo.x, hi.y, lo.z)
        var mesh = Mesh()
        mesh.box(lo.simd, hi.simd, bevel: 0.02, tone)
        var row = Float(lo.z)
        while row < Float(hi.z) - 0.05 {
            var at = Float(lo.x) - Float(rng.next()) * 0.3
            let far = min(Float(hi.z), row + 0.55)
            while at < Float(hi.x) - 0.03 {
                let next = at + 0.6 + 0.4 * Float(rng.next())
                let shape = Slab(
                    across: span(max(at, Float(lo.x)) + 0.008, min(next, Float(hi.x)) - 0.008), rise: span(row + 0.008, far - 0.008),
                    depth: 0 ... (0.012 + Float(rng.next()) * 0.008), bevel: 0.014
                )
                mesh.slab(.ground(hi.y), shape, tone.varied(&rng, 0.18))
                at = next
            }
            row = far
        }
        put(mesh, .stone, under: node)
    }

    /// Trodden soil that thins out into the game's own grass instead of ending in a hard diamond.
    private func soil(_ lo: SCNVector3, _ hi: SCNVector3, _ tone: RGB, fade: Float, under node: SCNNode?) {
        var mesh = Mesh()
        let step: Float = 0.12, level = Float(hi.y)
        var rng = rng(lo.x, hi.y, hi.x)
        let columns = Int(Float(hi.x - lo.x) / step) + 1, rows = Int(Float(hi.z - lo.z) / step) + 1
        // Low-frequency wobble for the edge.
        let waves = (0 ..< 5).map { _ in
            SIMD3(Float(rng.next()) * 3 + 0.8, Float(rng.next()) * 3 + 0.8, Float(rng.next()) * 6)
        }
        func corner(_ column: Int, _ row: Int) -> (point: SIMD3<Float>, colour: SIMD4<Float>) {
            let across = min(Float(hi.x), Float(lo.x) + Float(column) * step), deep = min(Float(hi.z), Float(lo.z) + Float(row) * step)
            let edge = min(across - Float(lo.x), Float(hi.x) - across, deep - Float(lo.z), Float(hi.z) - deep)
            let wobble = waves.reduce(Float(0)) { $0 + sin(across * $1.x + deep * $1.y + $1.z) } / 5
            var colour = Mesh.linear(tone)
            colour.w = max(0, min(1, (edge / fade) * 0.95 + wobble * 0.45))
            return ([across, level, deep], colour)
        }
        for column in 0 ..< columns {
            for row in 0 ..< rows {
                let quad = [corner(column, row), corner(column, row + 1), corner(column + 1, row + 1), corner(column + 1, row)]
                guard quad.contains(where: { $0.colour.w > 0.01 }) else { continue }
                for index in [0, 1, 2, 0, 2, 3] {
                    mesh.points.append(quad[index].point)
                    mesh.normals.append([0, 1, 0])
                    mesh.colours.append(quad[index].colour)
                    mesh.uvs.append([0, 0])
                }
            }
        }
        put(mesh, .earth, faded: true, under: node)?.castsShadow = false
    }

    /// Pebbles and grass tufts scattered over a yard, thicker towards its edge.
    private func scatter(width: CGFloat, depth: CGFloat) {
        var rng = rng(width, 3, depth)
        var grass = Mesh(), stones = Mesh()
        for _ in 0 ..< Int(width * depth * 5) {
            let across = Float(rng.next() * width), deep = Float(rng.next() * depth)
            let edge = min(across, deep, Float(width) - across, Float(depth) - deep)
            guard Float(rng.next()) < 1.1 - edge * 0.85, edge > 0.3 else { continue }
            for _ in 0 ..< 9 {
                let foot = SIMD3(across + Float(rng.jitter(0.22)), 0, deep + Float(rng.jitter(0.22)))
                let high = 0.10 + Float(rng.next()) * 0.17
                let tip = foot + [Float(rng.jitter(0.16)), high, Float(rng.jitter(0.16))]
                let blade = [foot - [0.014, 0, -0.014], foot + [0.014, 0, -0.014], tip]
                grass.tri(blade, Mesh.linear(Tone.grass.varied(&rng, 0.4)), normal: simd_normalize([0.2, 1, 0.2]))
            }
            if rng.next() > 0.8 {
                let seed = UInt64(across * 977 + deep * 31)
                stones.blob([across + 0.1, 0.02, deep], [0.05, 0.035, 0.06], Tone.rubble.varied(&rng, 0.3), seed: seed)
            }
        }
        put(grass, .leaf)
        put(stones, .stone)
    }
}
