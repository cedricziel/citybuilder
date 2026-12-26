// The shared props with real staves, slats, stones and cloth.
import AppKit
import SceneKit

extension Builder {
    func richFence(from start: SCNVector3, to end: SCNVector3, height: CGFloat) {
        var rng = rng(start.x, height, end.z)
        var mesh = Mesh()
        let delta = end - start, posts = max(Int(delta.length / 1.2), 1)
        var tops: [SIMD3<Float>] = []
        for index in 0 ... posts {
            let foot = (start + delta * (CGFloat(index) / CGFloat(posts))).simd
            let top = foot + [Float(rng.jitter(0.1)), Float(height) + Float(rng.jitter(0.12)), Float(rng.jitter(0.1))]
            let post = Rod(radius: 0.07, tip: 0.055, sides: 7, cap: Tone.pale.scaled(0.8), seed: Float(rng.next()) * 20)
            mesh.rod(foot, top, post, Tone.board.scaled(0.72).varied(&rng, 0.3))
            tops.append(top)
        }
        let along = simd_normalize(delta.simd) * 0.1
        for index in 0 ..< posts {
            for level in [Float(0.42), 0.8] {
                let lift = { (point: SIMD3<Float>) in SIMD3(point.x, point.y * level + Float(rng.jitter(0.07)), point.z) }
                let rail = Rod(radius: 0.042, tip: 0.032, sides: 6, cap: Tone.pale, seed: Float(rng.next()) * 20)
                mesh.rod(lift(tops[index]) - along, lift(tops[index + 1]) + along, rail, Tone.board.varied(&rng, 0.3))
            }
        }
        put(mesh, .wood)
    }

    func richLogStack(at base: SCNVector3, length: CGFloat, rows: Int, alongX: Bool, radius: CGFloat) {
        var rng = rng(base.x, length, base.z)
        var mesh = Mesh()
        for row in 0 ..< rows {
            for index in 0 ..< (rows - row + 1) {
                let across = CGFloat(index) * radius * 2 + CGFloat(row) * radius, shift = rng.jitter(0.16)
                let offset = alongX ? SCNVector3(shift, 0, across) : SCNVector3(across, 0, shift)
                let mid = base + offset + SCNVector3(0, radius + CGFloat(row) * radius * 1.7, 0)
                let half = alongX ? SCNVector3(length / 2, 0, 0) : SCNVector3(0, 0, length / 2)
                log(from: (mid - half).simd, to: (mid + half).simd, radius: Float(radius), &rng, &mesh)
            }
        }
        put(mesh, .wood)
    }

    private func log(from start: SIMD3<Float>, to end: SIMD3<Float>, radius: Float, _ rng: inout Rng, _ mesh: inout Mesh) {
        let fat = radius * (0.88 + 0.16 * Float(rng.next()))
        let trunk = Rod(radius: fat, tip: fat * 0.94, sides: 10, cap: Tone.pale.varied(&rng, 0.2), seed: Float(rng.next()) * 30)
        mesh.rod(start, end, trunk, Tone.board.scaled(0.7).varied(&rng, 0.35))
        let axis = simd_normalize(end - start)
        mesh.rod(end, end + axis * 0.006, Rod(radius: fat * 0.45, cap: Tone.pale.scaled(0.72)), Tone.board)
    }

    func richBarrel(at base: SCNVector3) {
        let radius: Float = 0.28, height: Float = 0.75, staves = 14
        var rng = rng(base.x, base.y, base.z)
        var mesh = Mesh(), iron = Mesh()
        let foot = base.simd
        let rings: [(level: Float, girth: Float)] = [(0, 0.86), (0.25, 0.97), (0.5, 1.0), (0.75, 0.97), (1, 0.86)]
        for stave in 0 ..< staves {
            let tone = Tone.board.varied(&rng, 0.35), seed = Float(rng.next()) * 20
            let from = (Float(stave) + 0.05) / Float(staves) * 2 * .pi, to = (Float(stave) + 0.95) / Float(staves) * 2 * .pi
            for (low, high) in zip(rings, rings.dropFirst()) {
                func point(_ angle: Float, _ ring: (level: Float, girth: Float)) -> SIMD3<Float> {
                    foot + [cos(angle) * radius * ring.girth, ring.level * height, sin(angle) * radius * ring.girth]
                }
                mesh.quad(
                    [point(from, low), point(from, high), point(to, high), point(to, low)], Mesh.linear(tone),
                    uv: [[seed + low.level, 0], [seed + high.level, 0], [seed + high.level, 0.1], [seed + low.level, 0.1]]
                )
            }
        }
        let lid = Rod(radius: radius * 0.82, sides: 14, cap: Tone.pale.scaled(0.75))
        mesh.rod(foot + [0, height - 0.05, 0], foot + [0, height - 0.03, 0], lid, Tone.board)
        for (level, girth) in [(Float(0.14), Float(0.945)), (0.32, 1.0), (0.68, 1.0), (0.86, 0.945)] {
            let middle = foot + [0, level * height, 0]
            iron.rod(middle - [0, 0.022, 0], middle + [0, 0.022, 0], Rod(radius: radius * girth, sides: 16), Tone.iron.shifted(0.08))
        }
        put(mesh, .wood)
        put(iron, .metal)
    }

    /// A ring of dressed stones round a well shaft.
    func richWellStones(at base: SCNVector3) {
        var mesh = Mesh()
        var rng = rng(base.x, 8, base.z)
        for row in 0 ..< 4 {
            for stone in 0 ..< 13 {
                let turn = (Float(stone) + (row % 2 == 0 ? 0 : 0.5)) / 13 * 2 * .pi, out = SIMD3(cos(turn), 0, sin(turn))
                let frame = Frame(
                    origin: base.simd + [0, Float(row) * 0.2, 0], along: [-out.z, 0, out.x], up: [0, 1, 0], out: out
                )
                let wide: Float = 0.172, tone = Tone.rubble.varied(&rng, 0.3)
                let face = Slab(
                    across: -wide ... wide,
                    rise: 0.008 ... 0.192,
                    depth: 0.5 ... (0.73 + Float(rng.next()) * 0.04),
                    bevel: 0.03
                )
                mesh.slab(frame, face, tone)
                let flat = Frame(origin: frame.origin + [0, 0.19, 0], along: frame.along, up: out, out: [0, 1, 0])
                mesh.slab(flat, Slab(across: -wide ... wide, rise: 0.5 ... 0.75, depth: -0.02 ... 0.01, bevel: 0.02), tone)
                let inner = Frame(origin: frame.origin, along: -frame.along, up: [0, 1, 0], out: -out)
                mesh.slab(inner, Slab(across: -0.12 ... 0.12, rise: 0 ... 0.2, depth: -0.5 ... -0.49, bevel: 0.01), tone.scaled(0.7))
            }
        }
        put(mesh, .stone)
    }

    func richWellRoof(at base: SCNVector3) {
        gableRoof(RoofSpec(
            lo: base + SCNVector3(-0.7, 1.75, -0.6), hi: base + SCNVector3(0.7, 0, 0.6), pitchDegrees: 38, overhang: 0.18,
            finish: .planks, gableFinish: .planks
        ))
    }

    func richCrate(at base: SCNVector3) {
        var rng = rng(base.x, 1, base.z)
        var mesh = Mesh()
        let lo = (base + SCNVector3(-0.3, 0, -0.3)).simd, hi = (base + SCNVector3(0.3, 0.55, 0.3)).simd
        mesh.box(lo, hi, bevel: 0.01, Tone.board.scaled(0.4))
        let sides = [(Frame.wall(.south(wallZ: CGFloat(hi.z))), lo.x), (Frame.wall(.east(wallX: CGFloat(hi.x))), lo.z)]
        for (frame, from) in sides {
            for slat in 0 ..< 4 {
                let level = lo.y + Float(slat) * 0.1375
                let shape = Slab(
                    across: span(from, from + 0.6), rise: span(level + 0.008, level + 0.13), depth: 0 ... 0.025,
                    bevel: 0.008, grainAcross: true, seed: Float(rng.next()) * 20
                )
                mesh.slab(frame, shape, Tone.pale.scaled(0.8).varied(&rng, 0.25))
            }
            for post in [from + 0.05, from + 0.55] {
                let shape = Slab(
                    across: span(post - 0.045, post + 0.045), rise: span(lo.y, hi.y), depth: 0.02 ... 0.05,
                    bevel: 0.01, seed: Float(rng.next()) * 20
                )
                mesh.slab(frame, shape, Tone.pale.scaled(0.7).varied(&rng, 0.25))
            }
        }
        for slat in 0 ..< 4 {
            let near = lo.z + Float(slat) * 0.15
            let shape = Slab(
                across: span(lo.x, hi.x), rise: span(near + 0.006, near + 0.144), depth: 0 ... 0.022,
                bevel: 0.008, grainAcross: true, seed: Float(rng.next()) * 20
            )
            mesh.slab(.ground(CGFloat(hi.y)), shape, Tone.pale.scaled(0.85).varied(&rng, 0.25))
        }
        put(mesh, .wood)
    }

    func richStall(at base: SCNVector3, cloth: NSColor) {
        var rng = rng(base.x, 2, base.z)
        var wood = Mesh()
        stallTimbers(at: base, &rng, &wood)
        awning(at: base.simd, RGB(cloth))
        goods(at: base.simd, &rng, &wood)
        put(wood, .wood)
    }

    private func stallTimbers(at base: SCNVector3, _ rng: inout Rng, _ wood: inout Mesh) {
        let foot = base.simd
        for corner in [SIMD2<Float>(-0.78, 0.48), [0.78, 0.48], [-0.78, -0.48], [0.78, -0.48]] {
            let bottom = foot + [corner.x, 0, corner.y]
            let top = foot + [corner.x, corner.y > 0 ? 1.62 : 2.0, corner.y]
            wood.rod(bottom, top, Rod(radius: 0.045, sides: 6, seed: Float(rng.next()) * 9), Tone.beam.shifted(0.08))
        }
        for board in 0 ..< 5 {
            let near = foot.z - 0.5 + Float(board) * 0.2
            let shape = Slab(
                across: span(foot.x - 0.85, foot.x + 0.85), rise: span(near, near + 0.19), depth: -0.03 ... 0.02,
                bevel: 0.01, grainAcross: true, seed: Float(rng.next()) * 9
            )
            wood.slab(.ground(base.y + 0.82), shape, Tone.pale.scaled(0.8).varied(&rng, 0.25))
        }
        for board in 0 ..< 3 {
            let level = foot.y + 0.28 + Float(board) * 0.18
            let shape = Slab(
                across: span(foot.x - 0.8, foot.x + 0.8), rise: span(level, level + 0.17), depth: 0 ... 0.03,
                bevel: 0.01, grainAcross: true, seed: Float(rng.next()) * 9
            )
            wood.slab(.wall(.south(wallZ: base.z + 0.5)), shape, Tone.board.varied(&rng, 0.25))
        }
    }

    /// A striped awning that sags between its poles, with a scalloped edge.
    private func awning(at foot: SIMD3<Float>, _ tone: RGB) {
        var fabric = Mesh()
        let stripes = 10, rows = 6
        func sheet(_ column: Int, _ row: Int) -> SIMD3<Float> {
            let across = Float(column) / Float(stripes), down = Float(row) / Float(rows)
            let sag = 0.10 * sin(across * .pi) * sin(down * .pi)
            return foot + [-1.0 + 2.0 * across, 2.05 - 0.5 * down - sag, -0.62 + 1.4 * down]
        }
        for stripe in 0 ..< stripes {
            let colour = Mesh.linear(stripe % 2 == 0 ? tone : RGB(0.86, 0.80, 0.68))
            for row in 0 ..< rows {
                fabric.quad([sheet(stripe, row + 1), sheet(stripe + 1, row + 1), sheet(stripe + 1, row), sheet(stripe, row)], colour)
            }
            let left = sheet(stripe, rows), right = sheet(stripe + 1, rows)
            let dip: SIMD3<Float> = (left + right) / 2 - [0, 0.24, 0]
            fabric.quad([left - [0, 0.17, 0], dip, right, left], colour, normal: [0, 0.3, 0.95])
            fabric.tri([dip, right - [0, 0.17, 0], right], colour, normal: [0, 0.3, 0.95])
        }
        put(fabric, .cloth)
    }

    /// Four trays of produce on the counter.
    private func goods(at foot: SIMD3<Float>, _ rng: inout Rng, _ wood: inout Mesh) {
        var fruit = Mesh()
        let kinds = [RGB(0.70, 0.22, 0.14), RGB(0.80, 0.52, 0.16), RGB(0.42, 0.52, 0.20), RGB(0.72, 0.62, 0.36)]
        for (tray, kind) in kinds.enumerated() {
            let x = foot.x - 0.6 + Float(tray) * 0.4
            wood.box(
                [x - 0.17, foot.y + 0.84, foot.z - 0.05], [x + 0.17, foot.y + 0.92, foot.z + 0.42], bevel: 0.01,
                Tone.board.varied(&rng, 0.2)
            )
            for _ in 0 ..< 16 {
                let centre: SIMD3<Float> = [
                    x + Float(rng.jitter(0.26)), foot.y + 0.95 + Float(rng.next()) * 0.04, foot.z + 0.18 + Float(rng.jitter(0.38))
                ]
                fruit.blob(centre, [0.05, 0.05, 0.05], kind.varied(&rng, 0.3), lumps: 0.02, seed: 9)
            }
        }
        put(fruit, .leaf)
    }

    /// The frame a sail cloth is laced to: two rails and crossbars, just proud of the cloth.
    func latticeSail(_ arm: SCNNode, length: CGFloat) {
        func bar(_ height: CGFloat, _ width: CGFloat, at position: SCNVector3) {
            let node = SCNNode(geometry: SCNBox(width: 0.04, height: height, length: width, chamferRadius: 0))
            node.geometry?.materials = [Finish.wood.material()]
            node.position = position
            arm.addChildNode(node)
        }
        for out in [CGFloat(0.06), 0.78] {
            bar(length * 0.76, 0.05, at: SCNVector3(0.07, length * 0.64, out))
        }
        for rung in 0 ... 5 {
            bar(0.045, 0.74, at: SCNVector3(0.07, length * (0.26 + 0.152 * CGFloat(rung)), 0.42))
        }
    }
}
