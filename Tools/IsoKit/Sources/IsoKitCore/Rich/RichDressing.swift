// Dressing: plants, cloth and goods that make a public building look lived in (design canvas, option C).
// Recipes call these in the richer look only. Nothing here lies over a window pane.
import AppKit
import SceneKit

enum Dressing {
    static let red = RGB(0.62, 0.16, 0.12), cream = RGB(0.86, 0.78, 0.58), teal = RGB(0.28, 0.40, 0.48)
    static let indigo = RGB(0.22, 0.27, 0.46), saffron = RGB(0.82, 0.56, 0.18), white = RGB(0.90, 0.85, 0.80)
    static let coral = RGB(0.85, 0.32, 0.20), butter = RGB(0.90, 0.78, 0.40)
    static let leaf = RGB(0.24, 0.34, 0.14)
}

extension Builder {
    /// Ivy, or with `blossom` a rose, climbing a wall from its foot.
    func climber(_ face: Face, along: CGFloat, width: CGFloat, height: CGFloat, blossom: RGB? = nil) {
        var rng = rng(along, height, width)
        var leaves = Mesh(), stems = Mesh(), flowers = Mesh()
        let frame = Frame.wall(face), steps = 14
        // The rose flowers sparingly: in full bloom its red outshouts the house.
        let bare = blossom == Blossom.rose ? 0.75 : 0.45
        for branch in 0 ..< 7 {
            var spot = SIMD2(Float(along) + Float(rng.jitter(0.3)), 0)
            let aim = Float(along) + (Float(branch) / 6 - 0.5) * Float(width)
            for step in 0 ..< steps {
                let next = SIMD2(
                    spot.x + (aim - spot.x) * 0.16 + Float(rng.jitter(0.14)),
                    spot.y + Float(height) / Float(steps) * (0.7 + 0.5 * Float(rng.next()))
                )
                let stem = Rod(radius: 0.016 * (1 - Float(step) / 18), sides: 4)
                stems.rod(frame.at(spot.x, spot.y, 0.05), frame.at(next.x, next.y, 0.05), stem, Tone.beam)
                let foliage = Foliage(count: 16 + 20 * step / steps, size: 0.034)
                leaves.leaves(
                    frame.at(next.x, next.y, 0.09),
                    frame.along * 0.17 + [0, 0.15, 0] + frame.out * 0.11,
                    foliage,
                    Dressing.leaf,
                    rng: &rng
                )
                if let blossom, rng.next() > bare {
                    for _ in 0 ..< 3 {
                        let bloom = frame.at(next.x + Float(rng.jitter(0.25)), next.y + Float(rng.jitter(0.2)), 0.2)
                        flowers.blob(bloom, [0.04, 0.04, 0.04], blossom.varied(&rng, 0.25), seed: 3)
                    }
                }
                spot = next
            }
        }
        put(stems, .wood)
        put(leaves, .leaf)
        if !Snow.isFalling { put(flowers, .cloth) }
    }

    /// A trough of flowers under the window whose middle is at `y`.
    func flowerBox(_ face: Face, along: CGFloat, y: CGFloat, _ colour: RGB) {
        var rng = rng(along, y, 1)
        let frame = Frame.wall(face), across = Float(along), level = Float(y) - 0.62
        var wood = Mesh(), leaves = Mesh(), flowers = Mesh()
        let trough = Slab(
            across: span(across - 0.42, across + 0.42), rise: span(level, level + 0.17), depth: 0.05 ... 0.30,
            bevel: 0.015, grainAcross: true
        )
        wood.slab(frame, trough, Tone.board)
        leaves.leaves(
            frame.at(across, level + 0.22, 0.2),
            frame.along * 0.44 + [0, 0.11, 0] + frame.out * 0.14,
            Foliage(count: 110, size: 0.03),
            Dressing.leaf,
            rng: &rng
        )
        for _ in 0 ..< 20 {
            let bloom = frame.at(across + Float(rng.jitter(0.84)), level + 0.24 + Float(rng.jitter(0.12)), 0.26 + Float(rng.jitter(0.14)))
            flowers.blob(bloom, [0.034, 0.034, 0.034], colour.varied(&rng, 0.3), seed: 5)
        }
        put(wood, .wood)
        put(leaves, .leaf)
        if !Snow.isFalling { put(flowers, .cloth) }
    }

    /// A round bush, or with `pot` a clipped shrub in a clay tub.
    func bush(at foot: SCNVector3, size: Float, _ blossom: RGB? = nil, pot: RGB? = nil) {
        var rng = rng(foot.x, CGFloat(size), foot.z)
        var leaves = Mesh(), flowers = Mesh(), clay = Mesh()
        var base = foot.simd
        if let pot {
            let tub = Rod(radius: 0.26 * size, tip: 0.36 * size, sides: 14, cap: Tone.earth)
            clay.rod(base, base + [0, 0.42 * size, 0], tub, pot)
            base.y += 0.34 * size
        }
        for _ in 0 ..< 6 {
            let spread = SIMD3(Float(rng.jitter(0.5)), 0, Float(rng.jitter(0.5))) * size
            let spot = base + spread + [0, (0.3 + Float(rng.next()) * 0.3) * size, 0]
            leaves.leaves(
                spot,
                SIMD3(0.34, 0.32, 0.34) * size,
                Foliage(count: 110, size: 0.036),
                Dressing.leaf.varied(&rng, 0.2),
                rng: &rng
            )
            guard let blossom else { continue }
            for _ in 0 ..< 5 {
                let lift = SIMD3(Float(rng.jitter(0.5)), 0.2 + Float(rng.jitter(0.3)), Float(rng.jitter(0.5))) * size
                flowers.blob(spot + lift, [0.035, 0.035, 0.035], blossom.varied(&rng, 0.2), seed: 8)
            }
        }
        put(clay, .stone)
        put(leaves, .leaf)
        if !Snow.isFalling { put(flowers, .cloth) }
    }

    /// Tied sacks, or with `heaped` open ones showing what they hold.
    func sacks(at foot: SCNVector3, count: Int, heaped: [RGB] = []) {
        var mesh = Mesh()
        var rng = rng(foot.x, 5, foot.z)
        for index in 0 ..< count {
            let spot = foot.simd + [
                Float(index % 3) * 0.42 + Float(rng.jitter(0.1)),
                0.24 + (index >= 3 ? 0.36 : 0),
                Float(index / 3) * 0.12 + Float(rng.jitter(0.1))
            ]
            mesh.blob(spot, [0.23, 0.28, 0.2], RGB(0.68, 0.58, 0.42).varied(&rng, 0.2), lumps: 0.16, seed: UInt64(index + 3))
            if heaped.isEmpty {
                mesh.rod(spot + [0, 0.22, 0], spot + [0.02, 0.36, 0], Rod(radius: 0.05, tip: 0.09, sides: 7), RGB(0.62, 0.53, 0.38))
            } else {
                mesh.blob(spot + [0, 0.24, 0], [0.16, 0.11, 0.15], heaped[index % heaped.count], lumps: 0.1, seed: 7)
            }
        }
        put(mesh, .cloth)
    }

    func bench(at foot: SCNVector3, length: CGFloat) {
        var mesh = Mesh()
        var rng = rng(foot.x, length, foot.z)
        let middle = foot.simd, half = Float(length) / 2
        for end in [-half + 0.15, half - 0.15] {
            mesh.box(middle + [end - 0.05, 0, -0.14], middle + [end + 0.05, 0.4, 0.14], bevel: 0.01, Tone.board.scaled(0.7))
        }
        mesh.box(middle + [-half, 0.4, -0.17], middle + [half, 0.47, 0.17], bevel: 0.015, Tone.board.varied(&rng, 0.2), seed: 3)
        put(mesh, .wood)
    }

    /// A banner hanging from a pole, pointed at its foot and edged in cream.
    func banner(_ face: Face, along: CGFloat, top: CGFloat, size: CGSize, _ colour: RGB) {
        var cloth = Mesh(), pole = Mesh()
        let frame = Frame.wall(face), across = Float(along), rail = Float(top)
        let half = Float(size.width) / 2, long = Float(size.height)
        pole.rod(
            frame.at(across - half - 0.08, rail, 0.13),
            frame.at(across + half + 0.08, rail, 0.13),
            Rod(radius: 0.03, sides: 6, cap: Tone.pale),
            Tone.pale.scaled(0.8)
        )
        for column in 0 ..< 6 {
            let left = across - half + 2 * half * Float(column) / 6, right = across - half + 2 * half * Float(column + 1) / 6
            let near = 0.13 + 0.03 * sin(Float(column) * 1.9), far = 0.13 + 0.03 * sin(Float(column + 1) * 1.9)
            let low = long - 0.22 * abs(left - across) / half, high = long - 0.22 * abs(right - across) / half
            cloth.quad(
                [
                    frame.at(left, rail - low, near),
                    frame.at(right, rail - high, far),
                    frame.at(right, rail, far),
                    frame.at(left, rail, near)
                ],
                Mesh.linear(column == 0 || column == 5 ? Dressing.cream : colour)
            )
        }
        let badge = frame.along * half * 0.4 + [0, half * 0.4, 0] + frame.out * 0.02
        cloth.blob(frame.at(across, rail - long * 0.42, 0.16), badge, Dressing.cream, lumps: 0.02, seed: 1)
        put(pole, .wood)
        put(cloth, .cloth)
    }

    /// A clock face with hour marks and hands.
    func clock(_ face: Face, along: CGFloat, y: CGFloat, radius: Float) {
        var plate = Mesh(), iron = Mesh()
        let frame = Frame.wall(face), centre = frame.at(Float(along), Float(y), 0.03)
        let dial = RGB(0.90, 0.86, 0.74)
        plate.rod(centre, centre + frame.out * 0.10, Rod(radius: radius * 1.14, sides: 32, cap: RGB(0.62, 0.47, 0.20)), Tone.beam)
        plate.rod(centre, centre + frame.out * 0.12, Rod(radius: radius, sides: 32, cap: dial), dial)
        func toward(_ turn: Float) -> SIMD3<Float> {
            frame.along * cos(turn) + frame.up * sin(turn)
        }
        let front = centre + frame.out * 0.13
        for hour in 0 ..< 12 {
            let way = toward(Float(hour) / 12 * 2 * .pi)
            iron.rod(front + way * radius * 0.76, front + way * radius * 0.93, Rod(radius: 0.022, sides: 4), Tone.iron)
        }
        for (turn, reach) in [(Float(0.7), Float(0.78)), (2.4, 0.52)] {
            iron.rod(front, front + toward(turn) * radius * reach, Rod(radius: 0.026, tip: 0.012, sides: 4), Tone.iron)
        }
        put(plate, .wood)
        put(iron, .metal)
    }

    /// A moulded course round the two seen sides of a block.
    func cornice(_ lo: SCNVector3, _ hi: SCNVector3, y: CGFloat, height: Float = 0.2, out: Float = 0.12) {
        var mesh = Mesh()
        var rng = rng(lo.x, y, hi.z)
        let sides = [
            (Frame.wall(.south(wallZ: hi.z)), Float(lo.x), Float(hi.x)),
            (Frame.wall(.east(wallX: hi.x)), Float(lo.z), Float(hi.z))
        ]
        for (frame, from, to) in sides {
            var at = from
            while at < to - 0.05 {
                let next = min(to + out, at + 0.75)
                let course = Slab(
                    across: span(at + 0.004, next - 0.004), rise: span(Float(y), Float(y) + height), depth: 0 ... out, bevel: 0.045
                )
                mesh.slab(frame, course, Tone.ashlar.varied(&rng, 0.12).scaled(1.06))
                at = next
            }
        }
        put(mesh, .stone)
    }

    /// Pennants on a sagging line from `from` to the top of a pole standing at `to`.
    func bunting(from: SCNVector3, to: SCNVector3, _ colours: [RGB]) {
        var cloth = Mesh(), rope = Mesh()
        let start = from.simd, end = to.simd
        rope.rod([end.x, 0, end.z], end + [0, 0.1, 0], Rod(radius: 0.06, sides: 6), Tone.board)
        func line(_ part: Float) -> SIMD3<Float> {
            start + (end - start) * part - [0, 1.2 * part * (1 - part), 0]
        }
        let flags = 20
        for index in 0 ..< flags {
            let near = Float(index) / Float(flags), far = Float(index + 1) / Float(flags)
            rope.rod(line(near), line(far), Rod(radius: 0.014, sides: 4), Tone.pale)
            let tip = (line(near) + line(far)) / 2 - [0, 0.3, 0]
            cloth.tri([line(near), line(far - 0.008), tip], Mesh.linear(colours[index % colours.count]))
        }
        put(rope, .wood)
        put(cloth, .cloth)
    }

    /// A paper lantern hanging below `at`, on an arm from `wall` where no eave holds it.
    func lantern(at hook: SCNVector3, _ colour: RGB, from wall: SCNVector3? = nil) {
        var paper = Mesh(), wood = Mesh()
        let top = hook.simd
        if let wall {
            wood.rod(wall.simd, top, Rod(radius: 0.025, sides: 5), Tone.iron)
        }
        wood.rod(top, top - [0, 0.16, 0], Rod(radius: 0.012, sides: 4), Tone.iron)
        paper.blob(top - [0, 0.38, 0], [0.19, 0.23, 0.19], colour, lumps: 0.02, seed: 2)
        for level in [Float(0.17), 0.61] {
            wood.rod(top - [0, level - 0.02, 0], top - [0, level + 0.02, 0], Rod(radius: 0.09, sides: 10, cap: Tone.beam), Tone.beam)
        }
        wood.rod(top - [0, 0.63, 0], top - [0, 0.82, 0], Rod(radius: 0.03, tip: 0.01, sides: 5), Dressing.saffron)
        put(paper, .cloth)
        put(wood, .wood)
    }
}

extension Builder {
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
    func washing(from start: SCNVector3, to end: SCNVector3, _ linen: [RGB]) {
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
