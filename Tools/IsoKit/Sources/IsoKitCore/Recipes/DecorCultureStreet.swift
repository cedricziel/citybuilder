// isokit: the statues and fountains of the other cultures (change add-decorations).
import SceneKit

extension Builder {
    private func block(_ half: Float, _ low: Float, _ high: Float, _ tone: RGB, _ mesh: inout Mesh) {
        let foot = SIMD3<Float>(2, 0, 2)
        mesh.box(foot + [-half, low, -half], foot + [half, high, half], bevel: 0.035, tone)
    }

    /// Flowers in clay pots at the four corners of a statue's steps.
    private func cornerPots(_ blossom: RGB, reach: Float = 1.3) {
        for corner in [SIMD2<Float>(-reach, reach), [reach, reach], [reach, -reach]] {
            bush(at: SCNVector3(CGFloat(2 + corner.x), 0, CGFloat(2 + corner.y)), size: 0.62, blossom, pot: CultureTone.terracotta)
        }
    }

    /// A marble figure with a raised arm, on a short column over two steps.
    func marbleStatue() {
        var stone = Mesh()
        let foot = SIMD3<Float>(2, 0, 2), marble = CultureTone.marble
        block(1.05, 0, 0.2, DecorTone.stone, &stone)
        block(0.72, 0.2, 0.42, marble.scaled(0.95), &stone)
        stone.rod(foot + [0, 0.42, 0], foot + [0, 2.0, 0], Rod(radius: 0.36, tip: 0.31, sides: 14), marble)
        block(0.45, 2.0, 2.18, marble, &stone)
        // Robe, shoulders, head, one arm down and one raised with a wreath.
        stone.rod(foot + [0, 2.18, 0], foot + [0, 3.55, 0], Rod(radius: 0.38, tip: 0.2, sides: 12), marble.scaled(1.05))
        stone.blob(foot + [0, 3.5, 0], [0.3, 0.2, 0.24], marble.scaled(1.05), lumps: 0, seed: 2)
        stone.blob(foot + [0, 3.93, 0], [0.19, 0.23, 0.19], marble.scaled(1.08), lumps: 0.02, seed: 3)
        stone.rod(foot + [-0.25, 3.52, 0], foot + [-0.42, 2.85, 0.12], Rod(radius: 0.09, tip: 0.06, sides: 6), marble)
        stone.rod(foot + [0.25, 3.52, 0], foot + [0.62, 4.15, 0.1], Rod(radius: 0.09, tip: 0.06, sides: 6), marble)
        var wreath = Mesh()
        for step in 0 ..< 10 {
            let angle = Float(step) / 10 * 2 * .pi
            wreath.blob(foot + [0.64 + cos(angle) * 0.17, 4.33 + sin(angle) * 0.17, 0.1], [0.07, 0.07, 0.07], CultureTone.brass, seed: 4)
        }
        put(stone, .stone)
        put(wreath, .metal)
        cornerPots(Dressing.coral)
    }

    /// A stone pagoda of three roofs with a bronze finial, on mossy steps.
    func pagoda() {
        var stone = Mesh(), roofs = Mesh(), bronze = Mesh(), moss = Mesh()
        let foot = SIMD3<Float>(2, 0, 2)
        block(1.05, 0, 0.22, CultureTone.darkStone, &stone)
        block(0.75, 0.22, 0.55, DecorTone.stone.scaled(0.85), &stone)
        var base: Float = 0.55
        for tier in 0 ..< 3 {
            let half = 0.46 - Float(tier) * 0.09, wall = 0.75 - Float(tier) * 0.1
            block(half, base, base + wall, DecorTone.stone.scaled(0.9), &stone)
            stone.box(
                foot + [-half * 0.45, base + 0.15, half - 0.02],
                foot + [half * 0.45, base + wall - 0.12, half + 0.02],
                bevel: 0.01,
                CultureTone.lacquer
            )
            stone.box(
                foot + [half - 0.02, base + 0.15, -half * 0.45],
                foot + [half + 0.02, base + wall - 0.12, half * 0.45],
                bevel: 0.01,
                CultureTone.lacquer
            )
            let eave = half * 2.15
            roofs.rod(foot + [0, base + wall, 0], foot + [0, base + wall + 0.1, 0], Rod(radius: eave, sides: 4), Tone.slate)
            roofs.rod(
                foot + [0, base + wall + 0.1, 0],
                foot + [0, base + wall + 0.42, 0],
                Rod(radius: eave * 0.95, tip: half * 0.7, sides: 4),
                Tone.slate.scaled(1.15)
            )
            base += wall + 0.4
        }
        bronze.rod(foot + [0, base, 0], foot + [0, base + 0.7, 0], Rod(radius: 0.05, tip: 0.015, sides: 6), CultureTone.brass)
        for disc in 0 ..< 3 {
            bronze.blob(
                foot + [0, base + 0.12 + Float(disc) * 0.18, 0],
                [0.16 - Float(disc) * 0.03, 0.045, 0.16 - Float(disc) * 0.03],
                CultureTone.brass,
                lumps: 0,
                seed: 1
            )
        }
        for (index, corner) in [SIMD2<Float>(-1.3, 1.25), [1.3, 1.3], [1.3, -1.25]].enumerated() {
            stone.blob(
                foot + [corner.x, 0.22, corner.y],
                [0.34, 0.3, 0.3],
                CultureTone.darkStone.scaled(1.2),
                lumps: 0.28,
                seed: UInt64(index + 3)
            )
            moss.blob(
                foot + [corner.x + 0.3, 0.08, corner.y - 0.08],
                [0.3, 0.14, 0.28],
                CultureTone.moss,
                lumps: 0.3,
                seed: UInt64(index + 9)
            )
        }
        put(stone, .stone)
        put(roofs, .stone)
        put(bronze, .metal)
        put(moss, .leaf)
    }

    /// A brass sphere of rings on a tiled, eight-sided plinth.
    func armillary() {
        var stone = Mesh(), brass = Mesh()
        let foot = SIMD3<Float>(2, 0, 2), sand = CultureTone.sandstone
        func drum(_ radius: Float, _ low: Float, _ high: Float, _ tone: RGB, tip: Float? = nil) {
            stone.rod(foot + [0, low, 0], foot + [0, high, 0], Rod(radius: radius, tip: tip ?? radius, sides: 8), tone)
        }
        drum(1.25, 0, 0.2, sand.scaled(0.92))
        drum(0.95, 0.2, 0.42, sand)
        drum(0.58, 0.42, 1.55, sand.scaled(1.1))
        drum(0.61, 0.75, 1.2, CultureTone.teal)
        drum(0.72, 1.55, 1.75, sand)
        drum(0.2, 1.75, 2.35, CultureTone.brass, tip: 0.09)
        let middle = foot + [0, 3.2, 0], radius: Float = 0.9
        func circle(_ one: SIMD3<Float>, _ two: SIMD3<Float>, radius: Float, thick: Float) {
            for step in 0 ..< 28 {
                let from = Float(step) / 28 * 2 * .pi, to = Float(step + 1) / 28 * 2 * .pi
                brass.rod(
                    middle + (one * cos(from) + two * sin(from)) * radius, middle + (one * cos(to) + two * sin(to)) * radius,
                    Rod(radius: thick, sides: 5), CultureTone.brass
                )
            }
        }
        let tilted = simd_normalize(SIMD3<Float>(1, 0.45, 0))
        circle([0, 1, 0], simd_normalize([1, 0, 1]), radius: radius, thick: 0.06)
        circle([0, 1, 0], simd_normalize([1, 0, -1]), radius: radius * 0.97, thick: 0.045)
        circle(tilted, [0, 0, 1], radius: radius * 1.02, thick: 0.075)
        let axis = simd_normalize(SIMD3<Float>(-0.45, 1, 0))
        brass.rod(middle - axis * 1.15, middle + axis * 1.15, Rod(radius: 0.035, sides: 5), CultureTone.brass)
        brass.blob(middle, [0.24, 0.24, 0.24], CultureTone.brass.scaled(1.15), lumps: 0, seed: 1)
        brass.blob(middle + axis * 1.2, [0.09, 0.09, 0.09], CultureTone.brass, lumps: 0, seed: 2)
        put(stone, .stone)
        put(brass, .metal)
        cornerPots(Dressing.butter, reach: 1.35)
    }

    // MARK: Fountains

    /// The ground and rim every culture's fountain stands in, as wide as the northern one.
    private func basin(ground: RGB, rim: RGB, sides: Int, _ stone: inout Mesh) {
        let middle = Fountain.middle
        ring(middle, Rim(radius: 3.15, thick: 0.75, height: 0.14, stones: 40), ground, &stone)
        ring(middle, Rim(radius: 2.7, thick: 0.36, height: 0.72, stones: sides), rim, &stone)
        add(SCNCylinder(radius: 2.36, height: 0.3), Finish.paint(Civic.pond).material(), at: SCNVector3(4, 0.36, 4))
    }

    private func bowl(_ rise: Float, radius: Float, _ tone: RGB, _ stone: inout Mesh) {
        let middle = Fountain.middle
        stone.rod(middle + [0, rise - 0.3, 0], middle + [0, rise, 0], Rod(radius: 0.3, tip: radius, sides: 20), tone)
        ring(middle + [0, rise - 0.05, 0], Rim(radius: radius + 0.04, thick: 0.16, height: 0.12, stones: 20), tone.scaled(1.05), &stone)
        add(
            SCNCylinder(radius: CGFloat(radius - 0.14), height: 0.2),
            Finish.paint(Civic.pond).material(),
            at: SCNVector3(4, CGFloat(rise) - 0.05, 4)
        )
    }

    private func basinPots(_ blossoms: [RGB], pot: RGB) {
        for (index, corner) in [SIMD2<Float>(1, 7), [7, 7], [7, 1], [1, 1]].enumerated() {
            bush(at: SCNVector3(CGFloat(corner.x), 0, CGFloat(corner.y)), size: 0.95, blossoms[index % blossoms.count], pot: pot)
        }
    }

    /// White marble with a band of blue tiles, a wide bowl and an urn above it.
    func marbleFountain() {
        var stone = Mesh()
        let middle = Fountain.middle, marble = CultureTone.marble
        basin(ground: CultureTone.terracotta.scaled(1.1), rim: marble, sides: 30, &stone)
        ring(middle + [0, 0.24, 0], Rim(radius: 2.73, thick: 0.05, height: 0.26, stones: 36), CultureTone.azulejo, &stone)
        stone.rod(middle + [0, 0.1, 0], middle + [0, 0.7, 0], Rod(radius: 0.62, tip: 0.36, sides: 12), marble)
        stone.rod(middle + [0, 0.6, 0], middle + [0, 1.95, 0], Rod(radius: 0.3, tip: 0.24, sides: 12), marble)
        bowl(2.17, radius: 1.25, marble, &stone)
        stone.rod(middle + [0, 2.1, 0], middle + [0, 2.6, 0], Rod(radius: 0.22, tip: 0.12, sides: 10), marble)
        stone.blob(middle + [0, 2.95, 0], [0.42, 0.45, 0.42], marble.scaled(1.05), lumps: 0, seed: 1)
        stone.rod(middle + [0, 3.3, 0], middle + [0, 3.55, 0], Rod(radius: 0.16, tip: 0.3, sides: 10), marble)
        put(stone, .stone)
        basinPots([Dressing.coral, Dressing.butter], pot: CultureTone.terracotta)
    }

    /// Dark stone round a rock with a small pine, fed by a bamboo pipe.
    func rockFountain() {
        var stone = Mesh(), bamboo = Mesh(), leaves = Mesh(), moss = Mesh()
        var rng = rng(5, 5, 5)
        let middle = Fountain.middle
        basin(ground: CultureTone.darkStone.scaled(1.35), rim: CultureTone.darkStone, sides: 16, &stone)
        let rocks: [(SIMD3<Float>, SIMD3<Float>)] = [
            ([0, 0.7, 0], [0.95, 0.8, 0.9]), ([-0.25, 1.45, -0.1], [0.62, 0.75, 0.6]), ([0.55, 0.75, 0.45], [0.55, 0.55, 0.5]),
            ([-0.2, 2.1, -0.15], [0.38, 0.45, 0.36]), ([-0.85, 0.55, 0.55], [0.45, 0.4, 0.45])
        ]
        for (index, rock) in rocks.enumerated() {
            stone.blob(middle + rock.0, rock.1, Tone.rock.scaled(1.05).varied(&rng, 0.15), lumps: 0.3, seed: UInt64(index + 21))
            moss.blob(
                middle + rock.0 + [0.05, rock.1.y * 0.75, 0.05],
                [rock.1.x * 0.6, 0.14, rock.1.z * 0.6],
                CultureTone.moss,
                lumps: 0.3,
                seed: UInt64(index + 31)
            )
        }
        // The pine leans out over the water.
        let trunk = middle + [-0.2, 2.4, -0.15], crook = trunk + [0.1, 0.5, 0], tip = crook + [0.55, 0.35, 0.15]
        bamboo.rod(trunk, crook, Rod(radius: 0.09, tip: 0.07, sides: 6), DecorTone.bark)
        bamboo.rod(crook, tip, Rod(radius: 0.07, tip: 0.03, sides: 6), DecorTone.bark)
        for (spot, size) in [(tip, Float(0.5)), (crook + [-0.3, 0.45, 0], 0.42), (crook + [0.1, 0.8, 0], 0.34)] {
            leaves.blob(spot, [size * 0.8, 0.14, size * 0.8], CultureTone.cypress, lumps: 0.3, seed: 8)
            leaves.leaves(spot, [size, 0.22, size], Foliage(count: 120, size: 0.06), CultureTone.cypress.scaled(1.25), rng: &rng)
        }
        let cane = RGB(0.62, 0.58, 0.26)
        for leg in [Float(-0.14), 0.14] {
            bamboo.rod(
                middle + [1.75 + leg, 0.2, -1.35],
                middle + [1.75 + leg, 1.55, -1.35],
                Rod(radius: 0.08, sides: 6),
                cane.scaled(0.85)
            )
        }
        bamboo.rod(middle + [2.0, 1.65, -1.55], middle + [0.8, 1.38, -0.55], Rod(radius: 0.12, sides: 8), cane)
        put(stone, .stone)
        put(bamboo, .wood)
        put(leaves, .leaf)
        put(moss, .leaf)
        basinPots([Dressing.white, CultureTone.blossom], pot: CultureTone.darkStone)
    }

    /// An eight-sided tiled basin with a low bowl and a brass spout.
    func tiledFountain() {
        var stone = Mesh(), brass = Mesh()
        let middle = Fountain.middle, sand = CultureTone.sandstone
        basin(ground: sand.scaled(1.05), rim: sand.scaled(1.15), sides: 8, &stone)
        ring(middle + [0, 0.2, 0], Rim(radius: 2.73, thick: 0.05, height: 0.3, stones: 8), CultureTone.teal, &stone)
        stone.rod(middle + [0, 0.1, 0], middle + [0, 1.3, 0], Rod(radius: 0.55, tip: 0.34, sides: 8), CultureTone.teal)
        bowl(1.52, radius: 1.15, sand.scaled(1.15), &stone)
        stone.rod(middle + [0, 1.45, 0], middle + [0, 2.3, 0], Rod(radius: 0.18, tip: 0.12, sides: 8), CultureTone.teal)
        bowl(2.45, radius: 0.55, sand.scaled(1.15), &stone)
        brass.blob(middle + [0, 2.72, 0], [0.2, 0.24, 0.2], CultureTone.brass, lumps: 0, seed: 1)
        brass.rod(middle + [0, 2.85, 0], middle + [0, 3.4, 0], Rod(radius: 0.08, tip: 0.01, sides: 8), CultureTone.brass)
        put(stone, .stone)
        put(brass, .metal)
        basinPots([Dressing.butter, Dressing.coral], pot: CultureTone.teal)
    }
}
