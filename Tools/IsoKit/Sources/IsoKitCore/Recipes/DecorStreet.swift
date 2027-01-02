// isokit: the decorations that also stand on paving (#428, change add-decorations): lamp, bench, statue and
// fountain. Design canvas: https://claude.ai/artifact/1NdNNSzaDcbfudU23TC1Bm (look B).
import SceneKit

enum Fountain {
    static let frames = 4
    static let middle = SIMD3<Float>(4, 0, 4)

    /// The arcs that fall from a bowl: where they start, how far and how deep they fall.
    struct Spray {
        let top: SIMD3<Float>, reach: Float, drop: Float, jets: Int

        /// A point of jet `jet`, `part` of the way down.
        func point(_ jet: Int, _ part: Float) -> SIMD3<Float> {
            let angle = Float(jet) / Float(jets) * 2 * .pi
            return top + SIMD3(cos(angle), 0, sin(angle)) * reach * part + [0, 0.55 * part - (drop + 0.55) * part * part, 0]
        }
    }

    static let sprays = [
        Spray(top: middle + [0, 1.98, 0], reach: 1.95, drop: 1.45, jets: 10),
        Spray(top: middle + [0, 3.12, 0], reach: 0.95, drop: 1.05, jets: 6)
    ]
}

extension Builder {
    /// An iron street lamp on a stone foot, with a hanging basket of flowers.
    func streetLamp() {
        var iron = Mesh(), glass = Mesh(), stone = Mesh(), plants = Plants()
        var rng = rng(4, 4, 4)
        let foot = SIMD3<Float>(2, 0, 2), basket = foot + [0.42, 1.78, 0]
        stone.box(foot + [-0.26, 0, -0.26], foot + [0.26, 0.3, 0.26], bevel: 0.04, DecorTone.stone)
        iron.rod(foot + [0, 0.28, 0], foot + [0, 2.75, 0], Rod(radius: 0.075, tip: 0.05, sides: 8), Tone.iron)
        lanternHead(at: foot + [0, 2.78, 0], &iron, &glass)
        iron.rod(foot + [0, 2.1, 0], foot + [0.42, 2.2, 0], Rod(radius: 0.028, sides: 5), Tone.iron)
        iron.rod(foot + [0.42, 2.2, 0], foot + [0.42, 1.95, 0], Rod(radius: 0.015, sides: 4), Tone.iron)
        plants.leaves.leaves(basket, [0.27, 0.2, 0.27], Foliage(count: 150, size: 0.05), Dressing.leaf.scaled(1.2), rng: &rng)
        for _ in 0 ..< 16 {
            let spot = basket + [Float(rng.jitter(0.44)), Float(rng.jitter(0.3)), Float(rng.jitter(0.44))]
            plants.blooms.blob(spot, [0.055, 0.05, 0.055], Dressing.coral.varied(&rng, 0.2), seed: 3)
        }
        put(stone, .stone)
        put(iron, .metal)
        put(glass, .cloth)
        put(plants.leaves, .leaf)
        if !Snow.isFalling { put(plants.blooms, .cloth) }
    }

    private func lanternHead(at foot: SIMD3<Float>, _ iron: inout Mesh, _ glass: inout Mesh) {
        glass.box(foot + [-0.15, 0, -0.15], foot + [0.15, 0.4, 0.15], bevel: 0.01, DecorTone.glow)
        for corner in [SIMD2<Float>(-0.16, -0.16), [0.16, -0.16], [-0.16, 0.16], [0.16, 0.16]] {
            let low = foot + [corner.x, -0.02, corner.y], high = foot + [corner.x * 1.1, 0.43, corner.y * 1.1]
            iron.rod(low, high, Rod(radius: 0.022, sides: 4), Tone.iron)
        }
        iron.box(foot + [-0.19, -0.05, -0.19], foot + [0.19, 0, 0.19], bevel: 0.01, Tone.iron)
        iron.rod(foot + [0, 0.42, 0], foot + [0, 0.66, 0], Rod(radius: 0.27, tip: 0.03, sides: 8), Tone.iron)
    }

    /// A slatted bench with a flower pot beside it. It faces +y, or with `east` +x; the back hides the other two.
    func bench(east: Bool) {
        var seat = Mesh(), back = Mesh(), iron = Mesh()
        var rng = rng(6, 2, east ? 3 : 4)
        func place(_ across: Float, _ rise: Float, _ out: Float) -> SIMD3<Float> {
            east ? [2 + out, rise, 2 - across] : [2 + across, rise, 2 + out]
        }
        func board(_ wood: inout Mesh, rise: ClosedRange<Float>, out: ClosedRange<Float>) {
            let one = place(-1.1, rise.lowerBound, out.lowerBound), two = place(1.1, rise.upperBound, out.upperBound)
            let tone = Tone.board.scaled(1.1).varied(&rng, 0.2)
            wood.box(simd_min(one, two), simd_max(one, two), bevel: 0.012, tone, seed: Float(rng.next()) * 9)
        }
        for slat in 0 ..< 4 {
            board(&seat, rise: 0.5 ... 0.57, out: (-0.28 + Float(slat) * 0.17) ... (-0.14 + Float(slat) * 0.17))
        }
        for slat in 0 ..< 3 {
            board(&back, rise: (0.72 + Float(slat) * 0.2) ... (0.87 + Float(slat) * 0.2), out: -0.38 ... -0.31)
        }
        for end in [Float(-0.9), 0.9] {
            iron.rod(place(end, 0, 0.3), place(end, 0.52, 0.3), Rod(radius: 0.045, sides: 6), Tone.iron)
            iron.rod(place(end, 0, -0.36), place(end, 1.32, -0.42), Rod(radius: 0.045, sides: 6), Tone.iron)
            iron.rod(place(end, 0.8, 0.32), place(end, 0.84, -0.38), Rod(radius: 0.035, sides: 5), Tone.iron)
        }
        // Swept where people sit, as the paving is where they walk.
        put(seat, .wood, snow: .dusted)
        put(back, .wood)
        put(iron, .metal)
        let pot = place(1.55, 0, 0)
        bush(at: SCNVector3(CGFloat(pot.x), 0, CGFloat(pot.z)), size: 0.8, Dressing.coral, pot: Tone.brick)
    }

    /// A bronze founder on a stone pedestal, with white flowers at the corners.
    func statue() {
        var stone = Mesh(), plants = Plants(evergreen: 0.9)
        var rng = rng(8, 8, 1)
        let foot = SIMD3<Float>(2, 0, 2)
        stone.box(foot + [-1.15, 0, -1.15], foot + [1.15, 0.22, 1.15], bevel: 0.04, DecorTone.stone.scaled(0.95))
        stone.box(foot + [-0.85, 0.22, -0.85], foot + [0.85, 0.42, 0.85], bevel: 0.04, DecorTone.stone)
        stone.box(foot + [-0.52, 0.42, -0.52], foot + [0.52, 1.7, 0.52], bevel: 0.05, DecorTone.stone.scaled(1.05))
        stone.box(foot + [-0.64, 1.7, -0.64], foot + [0.64, 1.88, 0.64], bevel: 0.05, DecorTone.stone.scaled(1.1))
        stone.box(foot + [-0.32, 0.8, 0.5], foot + [0.32, 1.35, 0.56], bevel: 0.02, RGB(0.50, 0.38, 0.20))
        put(stone, .stone)
        add(SCNCylinder(radius: 0.28, height: 2.3), Finish.paint(Civic.bronze).material(), at: SCNVector3(2, 3.03, 2))
        for corner in [SIMD2<Float>(-1.35, 1.35), [1.35, 1.35], [1.35, -1.35], [-1.35, -1.35]] {
            for index in 0 ..< 3 {
                let along = Float(index - 1) * 0.3
                let shift: SIMD3<Float> = corner.y > 0 ? [corner.x < 0 ? along : -along, 0, 0] : [0, 0, along]
                flowers(foot + [corner.x, 0.02, corner.y] + shift, height: 0.34, Dressing.white, &rng, &plants)
            }
        }
        put(plants)
    }

    /// Basin, bowl and a small bowl on top, in a ring of slabs with a flower pot at each corner. The water is the
    /// moving part.
    func fountain() {
        var stone = Mesh()
        let middle = Fountain.middle
        ring(middle, Rim(radius: 3.15, thick: 0.75, height: 0.14, stones: 40), DecorTone.stone.scaled(0.92), &stone)
        ring(middle, Rim(radius: 2.7, thick: 0.36, height: 0.72, stones: 30), DecorTone.stone, &stone)
        pool(rise: 0.36, radius: 2.36)
        stone.rod(middle + [0, 0.1, 0], middle + [0, 1.75, 0], Rod(radius: 0.42, tip: 0.24, sides: 12), DecorTone.stone)
        stone.rod(middle + [0, 1.6, 0], middle + [0, 1.95, 0], Rod(radius: 0.3, tip: 1.2, sides: 20), DecorTone.stone.scaled(1.04))
        ring(middle + [0, 1.9, 0], Rim(radius: 1.24, thick: 0.16, height: 0.12, stones: 20), DecorTone.stone.scaled(1.06), &stone)
        pool(rise: 1.85, radius: 1.08)
        stone.rod(middle + [0, 1.9, 0], middle + [0, 2.95, 0], Rod(radius: 0.2, tip: 0.13, sides: 10), DecorTone.stone)
        stone.rod(middle + [0, 2.85, 0], middle + [0, 3.08, 0], Rod(radius: 0.14, tip: 0.56, sides: 16), DecorTone.stone.scaled(1.06))
        pool(rise: 2.95, radius: 0.5)
        stone.blob(middle + [0, 3.3, 0], [0.2, 0.3, 0.2], DecorTone.stone.scaled(1.1), lumps: 0, seed: 1)
        for (index, corner) in [SIMD2<Float>(1, 7), [7, 7], [7, 1], [1, 1]].enumerated() {
            bush(
                at: SCNVector3(CGFloat(corner.x), 0, CGFloat(corner.y)),
                size: 0.95,
                index % 2 == 0 ? Dressing.coral : Dressing.butter,
                pot: Tone.brick
            )
        }
        put(stone, .stone)
    }

    private func pool(rise: CGFloat, radius: CGFloat) {
        add(SCNCylinder(radius: radius, height: 0.3), Finish.paint(Civic.pond).material(), at: SCNVector3(4, rise, 4))
    }

    /// The falling water: arcs that swell as the water runs down them, and splashes where they land. A quarter of
    /// the way on with each frame, so the last leads back to the first. Icicles in winter.
    func fountainWater(frame: Int, _ sprays: [Fountain.Spray] = Fountain.sprays) {
        var water = Mesh()
        for spray in sprays {
            for jet in 0 ..< spray.jets {
                if Snow.isFalling {
                    icicle(spray, jet, &water)
                } else {
                    arc(spray, jet, turn: Float(frame % Fountain.frames) / Float(Fountain.frames), &water)
                }
            }
        }
        put(water, .cloth)
    }

    private func arc(_ spray: Fountain.Spray, _ jet: Int, turn: Float, _ water: inout Mesh) {
        let steps = 12
        // Neighbouring jets are out of step, so the whole does not pulse.
        let shift = turn + Float(jet) * 0.37
        func width(_ part: Float) -> Float {
            0.038 + 0.02 * sin(2 * .pi * (part * 2 - shift))
        }
        for step in 0 ..< steps {
            let part = Float(step) / Float(steps), next = Float(step + 1) / Float(steps)
            water.rod(spray.point(jet, part), spray.point(jet, next), Rod(radius: width(part), tip: width(next), sides: 5), DecorTone.water)
        }
        let landing = spray.point(jet, 1), splash = 0.5 + 0.5 * sin(2 * .pi * (2 - shift))
        for drop in 0 ..< 3 {
            let angle = Float(drop) * 2.1 + Float(jet), reach = 0.08 + 0.1 * splash
            let spot = landing + [cos(angle) * reach, 0.03 + 0.09 * (1 - splash), sin(angle) * reach]
            water.blob(spot, SIMD3(repeating: 0.045), DecorTone.water, lumps: 0, seed: 2)
        }
    }

    private func icicle(_ spray: Fountain.Spray, _ jet: Int, _ water: inout Mesh) {
        let rim = spray.point(jet, 0), out = simd_normalize(spray.point(jet, 1) * [1, 0, 1] - rim * [1, 0, 1])
        let hook = rim + out * spray.reach * 0.42
        water.rod(hook, hook - [0, 0.45 + 0.15 * Float(jet % 3), 0], Rod(radius: 0.075, tip: 0.015, sides: 5), DecorTone.ice)
    }
}
