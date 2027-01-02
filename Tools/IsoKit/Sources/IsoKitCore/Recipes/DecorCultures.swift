// isokit: tree, lamp, statue and fountain as a Mediterranean, East Asian and Middle Eastern town has them
// (change add-decorations). They keep the northern pieces' footprints, and the fountains the northern rim, where
// people stand.
import SceneKit

enum CultureTone {
    static let blossom = RGB(0.84, 0.50, 0.57), cypress = RGB(0.13, 0.27, 0.11), palm = RGB(0.29, 0.40, 0.13)
    static let marble = RGB(0.82, 0.79, 0.72), limewash = RGB(0.84, 0.80, 0.70), terracotta = RGB(0.62, 0.30, 0.18)
    static let azulejo = RGB(0.16, 0.32, 0.55), darkStone = RGB(0.38, 0.38, 0.38), moss = RGB(0.25, 0.31, 0.13)
    static let lacquer = RGB(0.50, 0.10, 0.07), paper = RGB(0.90, 0.28, 0.12), sandstone = RGB(0.72, 0.56, 0.36)
    static let brass = RGB(0.66, 0.48, 0.18), teal = RGB(0.10, 0.42, 0.42)
}

extension Recipes {
    static let decorCultures: [Recipe] = [
        cultureDecor(
            "mediterranean", tree: { $0.cypress($1) }, lamp: { $0.pierLamp() }, statue: { $0.marbleStatue() },
            fountain: ({ $0.marbleFountain() }, FountainSprays.mediterranean)
        ),
        cultureDecor(
            "east-asian", tree: { $0.cherryTree($1) }, lamp: { $0.paperLantern() }, statue: { $0.pagoda() },
            fountain: ({ $0.rockFountain() }, FountainSprays.eastAsian)
        ),
        cultureDecor(
            "middle-eastern", tree: { $0.datePalm($1) }, lamp: { $0.brassLamp() }, statue: { $0.armillary() },
            fountain: ({ $0.tiledFountain() }, FountainSprays.middleEastern)
        )
    ].flatMap(\.self)

    private static func cultureDecor(
        _ look: String, tree: @escaping (Builder, Int) -> Void, lamp: @escaping (Builder) -> Void,
        statue: @escaping (Builder) -> Void, fountain: (still: (Builder) -> Void, sprays: [Fountain.Spray])
    ) -> [Recipe] {
        (0 ..< 3).map { shape in
            piece("decor-tree-\(look)" + (shape == 0 ? "" : "-v\(shape)"), of: "decor-tree", heightPx: 112) { tree($0, shape) }
        } + [
            piece("decor-lamp-\(look)", of: "decor-lamp", heightPx: 80, lamp),
            piece("decor-statue-\(look)", of: "decor-statue", heightPx: 96, statue),
            Recipe(
                id: "decor-fountain-\(look)", entry: "decor-fountain", cell: SpriteCell(footprint: 2, heightPx: 128),
                constructionFrames: 0, operationalFrames: Fountain.frames,
                moving: MovingPart(name: "water") { $0.fountainWater(frame: $1, fountain.sprays) }, plot: nil
            ) { kit, _ in fountain.still(kit) }
        ]
    }
}

/// Where each culture's water leaves its bowls.
enum FountainSprays {
    private static func spray(_ rise: Float, reach: Float, drop: Float, jets: Int) -> Fountain.Spray {
        Fountain.Spray(top: Fountain.middle + [0, rise, 0], reach: reach, drop: drop, jets: jets)
    }

    static let mediterranean = [spray(2.2, reach: 1.95, drop: 1.65, jets: 8), spray(3.5, reach: 0.9, drop: 1.15, jets: 4)]
    static let eastAsian = [spray(2.45, reach: 1.7, drop: 1.9, jets: 3), spray(1.6, reach: 1.9, drop: 1.05, jets: 5)]
    static let middleEastern = [spray(1.55, reach: 1.75, drop: 1.0, jets: 8), spray(2.5, reach: 0.7, drop: 0.85, jets: 4)]
}

// MARK: Trees

extension Builder {
    /// A cherry in blossom over a ring of dark stones, petals on the ground. Bare in winter.
    func cherryTree(_ shape: Int) {
        var rng = rng(CGFloat(shape + 1), 6, 2)
        let foot = SIMD3<Float>(2, 0, 2), size = 0.95 + Float(shape) * 0.05
        broadleaf(Broadleaf(foot: foot, height: 5.2 * size, crown: 1.56 * size, colour: CultureTone.blossom, seed: shape + 11))
        var stone = Mesh(), earth = Mesh(), petals = Mesh()
        earth.blob(foot + [0, 0.02, 0], [0.92, 0.09, 0.92], RGB(0.33, 0.25, 0.17), lumps: 0.03, seed: 2)
        ring(foot, Rim(radius: 1.0, thick: 0.22, height: 0.12, stones: 12), CultureTone.darkStone, &stone)
        for _ in 0 ..< 60 {
            let spot = foot + [Float(rng.jitter(2.4)), 0.1, Float(rng.jitter(2.4))]
            petals.blob(spot, [0.05, 0.02, 0.05], CultureTone.blossom.scaled(1.1), lumps: 0, seed: 3)
        }
        put(earth, .earth)
        put(stone, .stone)
        if !Snow.isFalling { put(petals, .cloth) }
    }

    /// A tall, slim cypress in a clay-edged square of earth.
    func cypress(_ shape: Int) {
        var rng = rng(CGFloat(shape + 1), 7, 3)
        let foot = SIMD3<Float>(2, 0, 2), height = 5.6 + Float(shape) * 0.35, wide: Float = 0.62 + Float(shape) * 0.03
        var wood = Mesh(), leaves = Mesh(), clay = Mesh(), earth = Mesh()
        wood.rod(foot, foot + [0, 1.0, 0], Rod(radius: 0.14, tip: 0.1, sides: 7), DecorTone.bark)
        leaves.blob(foot + [0, height * 0.5, 0], [wide * 0.6, height * 0.4, wide * 0.6], CultureTone.cypress.scaled(0.5), seed: 9)
        let clumps = 16
        for index in 0 ..< clumps {
            // Widest a third of the way up, and drawn out to a point.
            let part = Float(index) / Float(clumps - 1)
            let girth = wide * (part < 0.3 ? 0.7 + part : 1 - (part - 0.3) * 1.25)
            let spot = foot + [Float(rng.jitter(0.12)), 0.85 + part * (height - 1.15), Float(rng.jitter(0.12))]
            let radius = SIMD3(girth, 0.42, girth)
            leaves.blob(spot, radius * 0.7, CultureTone.cypress.scaled(0.6), lumps: 0.2, seed: UInt64(index + 4))
            leaves.leaves(spot, radius, Foliage(count: 170, size: 0.06), CultureTone.cypress.varied(&rng, 0.2), rng: &rng)
        }
        earth.box(foot + [-0.72, 0, -0.72], foot + [0.72, 0.1, 0.72], bevel: 0.02, RGB(0.33, 0.25, 0.17))
        for side in [SIMD2<Float>(0, -0.8), [0, 0.8], [-0.8, 0], [0.8, 0]] {
            let half: SIMD2<Float> = side.x == 0 ? [0.9, 0.1] : [0.1, 0.9]
            clay.box(
                foot + [side.x - half.x, 0, side.y - half.y], foot + [side.x + half.x, 0.18, side.y + half.y],
                bevel: 0.03, CultureTone.terracotta
            )
        }
        put(wood, .wood)
        put(leaves, .leaf)
        put(earth, .earth)
        put(clay, .stone)
    }

    /// A date palm: a ringed, leaning trunk, a crown of fronds and two bunches of dates.
    func datePalm(_ shape: Int) {
        var rng = rng(CGFloat(shape + 1), 2, 9)
        let foot = SIMD3<Float>(2, 0, 2), height = 4.5 + Float(shape) * 0.3
        let lean: SIMD3<Float> = [[0.45, 0, 0.1], [-0.35, 0, 0.3], [0.1, 0, -0.45]][shape]
        var wood = Mesh(), leaves = Mesh(), dates = Mesh(), stone = Mesh()
        func trunk(_ part: Float) -> SIMD3<Float> {
            foot + lean * part * part + [0, height * part, 0]
        }
        let rings = 14
        for index in 0 ..< rings {
            let low = Float(index) / Float(rings), high = Float(index + 1) / Float(rings)
            let girth = 0.22 - 0.07 * low
            wood.rod(trunk(low), trunk(high), Rod(radius: girth * 0.8, tip: girth * 1.12, sides: 8), DecorTone.bark.scaled(1.25))
        }
        let head = trunk(1)
        for frond in 0 ..< 11 {
            let angle = Float(frond) / 11 * 2 * .pi + Float(rng.jitter(0.3))
            let out = SIMD3(cos(angle), 0, sin(angle)), across = SIMD3(-out.z, 0, out.x)
            let reach = 1.75 + Float(rng.next()) * 0.35, rise: Float = frond % 3 == 0 ? 1.25 : 0.7
            func spine(_ part: Float) -> SIMD3<Float> {
                head + out * reach * part + [0, rise * part * 2 - (rise + 0.85) * part * part * 1.4, 0]
            }
            let tone = CultureTone.palm.varied(&rng, 0.18)
            for step in 0 ..< 12 {
                let part = Float(step) / 12, next = Float(step + 1) / 12
                leaves.rod(spine(part), spine(next), Rod(radius: 0.035, tip: 0.02, sides: 4), tone)
                let blade = 0.55 * (1 - part * 0.6)
                for side in [Float(-1), 1] {
                    let tip = spine(next) + across * side * blade + out * blade * 0.5 - [0, blade * 0.35, 0]
                    leaves.rod(spine(part), tip, Rod(radius: 0.075, tip: 0.008, sides: 3), tone)
                }
            }
        }
        for bunch in [Float(0.6), 3.4] {
            let hang = head + SIMD3(cos(bunch), 0, sin(bunch)) * 0.32 - [0, 0.35, 0]
            for _ in 0 ..< 18 {
                let spot = hang + [Float(rng.jitter(0.3)), Float(rng.jitter(0.45)), Float(rng.jitter(0.3))]
                dates.blob(spot, [0.07, 0.09, 0.07], Dressing.saffron.scaled(0.8).varied(&rng, 0.2), lumps: 0, seed: 5)
            }
        }
        ring(foot, Rim(radius: 0.9, thick: 0.22, height: 0.16, stones: 8), CultureTone.teal, &stone)
        put(wood, .wood)
        put(leaves, .leaf)
        put(dates, .cloth)
        put(stone, .stone)
    }
}

// MARK: Lamps

extension Builder {
    /// A limewashed pier with a band of blue tiles and a clay cap, and a glazed lantern on top.
    func pierLamp() {
        var stone = Mesh(), iron = Mesh(), glass = Mesh()
        let foot = SIMD3<Float>(2, 0, 2)
        func slab(_ half: Float, _ low: Float, _ high: Float, _ tone: RGB) {
            stone.box(foot + [-half, low, -half], foot + [half, high, half], bevel: 0.025, tone)
        }
        slab(0.3, 0, 0.24, DecorTone.stone)
        slab(0.19, 0.24, 1.9, CultureTone.limewash)
        slab(0.2, 1.55, 1.72, CultureTone.azulejo)
        slab(0.29, 1.9, 2.04, CultureTone.terracotta)
        glass.box(foot + [-0.17, 2.1, -0.17], foot + [0.17, 2.55, 0.17], bevel: 0.01, DecorTone.glow)
        for corner in [SIMD2<Float>(-0.19, -0.19), [0.19, -0.19], [-0.19, 0.19], [0.19, 0.19]] {
            iron.rod(foot + [corner.x, 2.04, corner.y], foot + [corner.x, 2.6, corner.y], Rod(radius: 0.028, sides: 4), Tone.iron)
        }
        stone.rod(foot + [0, 2.58, 0], foot + [0, 2.98, 0], Rod(radius: 0.36, tip: 0.04, sides: 4), CultureTone.terracotta)
        put(stone, .stone)
        put(iron, .metal)
        put(glass, .cloth)
    }

    /// A red post with a crossbeam under a small tiled roof, and a paper lantern hanging from it.
    func paperLantern() {
        var wood = Mesh(), paper = Mesh(), stone = Mesh(), roof = Mesh()
        let foot = SIMD3<Float>(2, 0, 2), hang = foot + [0.5, 2.15, 0]
        stone.box(foot + [-0.24, 0, -0.24], foot + [0.24, 0.26, 0.24], bevel: 0.05, CultureTone.darkStone)
        wood.rod(foot + [0, 0.24, 0], foot + [0, 2.95, 0], Rod(radius: 0.09, sides: 6), CultureTone.lacquer)
        wood.box(foot + [-0.28, 2.68, -0.06], foot + [0.78, 2.8, 0.06], bevel: 0.02, CultureTone.lacquer)
        wood.rod(hang + [0, 0.56, 0], hang + [0, 0.3, 0], Rod(radius: 0.015, sides: 4), Tone.iron)
        paper.blob(hang, [0.3, 0.36, 0.3], CultureTone.paper, lumps: 0, seed: 1)
        for rise in [Float(-0.34), 0.34] {
            wood.rod(hang + [0, rise - 0.04, 0], hang + [0, rise + 0.04, 0], Rod(radius: 0.15, sides: 8), Tone.iron)
        }
        wood.rod(hang - [0, 0.36, 0], hang - [0, 0.62, 0], Rod(radius: 0.045, tip: 0.02, sides: 4), Dressing.saffron)
        roof.rod(foot + [0, 2.93, 0], foot + [0, 3.18, 0], Rod(radius: 0.38, tip: 0.05, sides: 4), Tone.slate)
        put(stone, .stone)
        put(wood, .wood)
        put(paper, .cloth)
        put(roof, .stone)
    }

    /// A sandstone column with a brass lantern under a pointed dome.
    func brassLamp() {
        var stone = Mesh(), brass = Mesh(), glass = Mesh()
        let foot = SIMD3<Float>(2, 0, 2)
        stone.rod(foot, foot + [0, 0.22, 0], Rod(radius: 0.34, sides: 8), CultureTone.teal)
        stone.rod(foot + [0, 0.2, 0], foot + [0, 1.9, 0], Rod(radius: 0.14, tip: 0.11, sides: 8), CultureTone.sandstone.scaled(1.08))
        stone.rod(foot + [0, 1.86, 0], foot + [0, 2.06, 0], Rod(radius: 0.13, tip: 0.27, sides: 8), CultureTone.sandstone)
        brass.rod(foot + [0, 2.06, 0], foot + [0, 2.14, 0], Rod(radius: 0.25, sides: 8), CultureTone.brass)
        glass.rod(foot + [0, 2.14, 0], foot + [0, 2.6, 0], Rod(radius: 0.17, tip: 0.24, sides: 8), DecorTone.glow)
        for rib in 0 ..< 8 {
            let angle = Float(rib) / 8 * 2 * .pi, out = SIMD3(cos(angle), 0, sin(angle))
            brass.rod(foot + out * 0.19 + [0, 2.14, 0], foot + out * 0.26 + [0, 2.6, 0], Rod(radius: 0.022, sides: 4), CultureTone.brass)
        }
        brass.blob(foot + [0, 2.7, 0], [0.3, 0.2, 0.3], CultureTone.brass, lumps: 0, seed: 1)
        brass.rod(foot + [0, 2.82, 0], foot + [0, 3.12, 0], Rod(radius: 0.11, tip: 0.01, sides: 8), CultureTone.brass)
        put(stone, .stone)
        put(brass, .metal)
        put(glass, .cloth)
    }
}
