// isokit: what the decorations share (#428, change add-decorations): dressed stones in a ring, flowers and
// the broadleaf tree.
import SceneKit

/// Which edge neighbours carry the same piece, in the bits of a road's arms (`scripts/art/roads.py`).
struct Joins {
    let mask: Int
    var east: Bool {
        mask & 1 != 0
    }

    var south: Bool {
        mask & 2 != 0
    }

    var west: Bool {
        mask & 4 != 0
    }

    var north: Bool {
        mask & 8 != 0
    }
}

enum DecorTone {
    static let linden = RGB(0.31, 0.42, 0.13), box = RGB(0.23, 0.36, 0.13), bark = RGB(0.33, 0.25, 0.18)
    static let stone = RGB(0.74, 0.69, 0.60), slab = RGB(0.54, 0.485, 0.41), swept = RGB(0.25, 0.27, 0.31), glow = RGB(0.98, 0.80, 0.42)
    static let water = RGB(0.80, 0.90, 0.96), ice = RGB(0.90, 0.96, 1.0)
}

/// A ring of dressed stones: a basin's rim, a tree's edging.
struct Rim {
    let radius: Float, thick: Float, height: Float, stones: Int
}

/// What grows in a piece: the green, and the blossoms or berries on it.
struct Plants {
    var leaves = Mesh(), blooms = Mesh()
    /// How many of the plants stand in winter, with berries.
    var evergreen = 0.45
}

extension Builder {
    func ring(_ centre: SIMD3<Float>, _ rim: Rim, _ tone: RGB, _ mesh: inout Mesh) {
        let radius = rim.radius, thick = rim.thick, height = rim.height, stones = rim.stones
        var rng = rng(CGFloat(radius), CGFloat(height), CGFloat(stones))
        // Few stones meet at their corners, as the sides of a polygon.
        let wide = radius * (stones <= 8 ? tan(.pi / Float(stones)) : .pi / Float(stones)) - 0.012
        for stone in 0 ..< stones {
            let turn = Float(stone) / Float(stones) * 2 * .pi, out = SIMD3(cos(turn), 0, sin(turn))
            let shade = tone.varied(&rng, 0.18)
            let face = Frame(origin: centre, along: [-out.z, 0, out.x], up: [0, 1, 0], out: out)
            mesh.slab(face, Slab(across: -wide ... wide, rise: 0 ... height, depth: (radius - thick) ... radius, bevel: 0.03), shade)
            let top = Frame(origin: centre + [0, height, 0], along: face.along, up: out, out: [0, 1, 0])
            mesh.slab(
                top,
                Slab(across: -wide ... wide, rise: (radius - thick) ... (radius + 0.03), depth: -0.03 ... 0.03, bevel: 0.025),
                shade.scaled(1.05)
            )
            let inner = Frame(origin: centre, along: -face.along, up: [0, 1, 0], out: -out)
            mesh.slab(
                inner,
                Slab(across: -wide ... wide, rise: 0 ... height, depth: -(radius - thick) ... -(radius - thick) + 0.02, bevel: 0.01),
                shade.scaled(0.7)
            )
        }
    }

    /// Stems and leaves with blooms on top; in winter low evergreens with red berries, or a bare bed.
    func flowers(_ spot: SIMD3<Float>, height: Float, _ colour: RGB, _ rng: inout Rng, _ plants: inout Plants) {
        if Snow.isFalling {
            guard rng.next() < plants.evergreen else { return }
            plants.leaves.leaves(spot + [0, 0.17, 0], [0.25, 0.2, 0.25], Foliage(count: 60, size: 0.06), RGB(0.16, 0.30, 0.13), rng: &rng)
            for _ in 0 ..< 7 {
                let at = spot + [Float(rng.jitter(0.44)), 0.24 + 0.16 * Float(rng.next()), Float(rng.jitter(0.44))]
                plants.blooms.blob(at, [0.065, 0.065, 0.065], RGB(0.62, 0.09, 0.07), lumps: 0.1, seed: 3)
            }
            return
        }
        plants.leaves.leaves(
            spot + [0, height * 0.4, 0],
            [0.24, height * 0.42, 0.24],
            Foliage(count: 46, size: 0.05),
            Dressing.leaf.scaled(1.25),
            rng: &rng
        )
        for _ in 0 ..< 7 {
            let at = spot + [Float(rng.jitter(0.42)), height * (0.75 + 0.4 * Float(rng.next())), Float(rng.jitter(0.42))]
            plants.blooms.blob(at, [0.075, 0.06, 0.075], colour.varied(&rng, 0.2), lumps: 0.3, seed: 4)
        }
    }

    func put(_ plants: Plants) {
        put(plants.leaves, .leaf)
        put(plants.blooms, Snow.isFalling ? .figure : .cloth) // berries carry no snow
    }
}

/// A broadleaf tree: where it stands, how tall it is and how far its crown reaches.
struct Broadleaf {
    let foot: SIMD3<Float>, height: Float, crown: Float, colour: RGB, seed: Int

    /// The middle of the crown.
    var middle: SIMD3<Float> {
        foot + [0, height - crown * 0.98, 0]
    }
}

extension Builder {
    /// Trunk, limbs and a crown of leaf clumps; bare limbs in winter.
    func broadleaf(_ tree: Broadleaf) {
        var rng = rng(CGFloat(tree.seed) * 3.1, CGFloat(tree.height), CGFloat(tree.crown))
        var wood = Mesh(), leaves = Mesh()
        let foot = tree.foot, crown = tree.crown
        let fork = foot + [Float(rng.jitter(0.2)), tree.height * 0.34, Float(rng.jitter(0.2))]
        wood.rod(foot, fork, Rod(radius: 0.19, tip: 0.14, sides: 9), DecorTone.bark)
        for root in 0 ..< 5 {
            let angle = Float(root) * 1.26 + 0.3
            wood.rod(
                foot + [0, 0.3, 0],
                foot + [cos(angle) * 0.34, 0.01, sin(angle) * 0.34],
                Rod(radius: 0.09, tip: 0.02, sides: 5),
                DecorTone.bark
            )
        }
        for limb in 0 ..< 9 {
            let angle = Float(limb) * 2.4, lift = Float(limb % 3) * 0.35, reach = crown * (0.75 - lift * 0.35)
            let end = tree.middle + SIMD3(cos(angle) * reach, crown * (lift + 0.05), sin(angle) * reach)
            let elbow = fork + (end - fork) * 0.5 + [0, 0.12, 0]
            wood.rod(fork, elbow, Rod(radius: 0.085, tip: 0.055, sides: 6), DecorTone.bark)
            wood.rod(elbow, end, Rod(radius: 0.055, tip: 0.025, sides: 5), DecorTone.bark)
            if Snow.isFalling { twigs(from: elbow, to: end, crown: crown, &rng, &wood) }
        }
        if !Snow.isFalling { foliage(tree, &rng, &leaves) }
        put(wood, .wood)
        put(leaves, .leaf)
    }

    /// The fine wood that gives a bare crown its outline.
    private func twigs(from elbow: SIMD3<Float>, to end: SIMD3<Float>, crown: Float, _ rng: inout Rng, _ wood: inout Mesh) {
        for twig in 0 ..< 9 {
            let from = elbow + (end - elbow) * (0.2 + 0.09 * Float(twig))
            let way = SIMD3(Float(rng.jitter(1)), 0.25 + Float(rng.next()) * 0.5, Float(rng.jitter(1))) * crown * 0.55
            wood.rod(from, from + way, Rod(radius: 0.028, tip: 0.01, sides: 4), DecorTone.bark.scaled(1.1))
            for _ in 0 ..< 3 {
                let split = from + way * (0.4 + 0.5 * Float(rng.next()))
                let sprig = SIMD3(Float(rng.jitter(0.7)), 0.1 + Float(rng.next()) * 0.3, Float(rng.jitter(0.7))) * crown * 0.4
                wood.rod(split, split + sprig, Rod(radius: 0.015, tip: 0.007, sides: 3), DecorTone.bark.scaled(1.15))
            }
        }
    }

    private func foliage(_ tree: Broadleaf, _ rng: inout Rng, _ leaves: inout Mesh) {
        let crown = tree.crown, clumps = 34
        leaves.blob(tree.middle, SIMD3(repeating: crown * 0.72), tree.colour.scaled(0.4), lumps: 0.2, seed: UInt64(tree.seed + 7))
        for index in 0 ..< clumps {
            let rise = 1 - 1.75 * (Float(index) + 0.5) / Float(clumps), angle = Float(index) * 2.4 + Float(tree.seed)
            let flat = max(0, 1 - rise * rise).squareRoot()
            let reach = crown * (0.68 + Float(rng.next()) * 0.14)
            let spot = tree.middle + SIMD3(cos(angle) * flat, rise * 0.95, sin(angle) * flat) * reach
            let size = crown * (0.30 + 0.10 * Float(rng.next()))
            let tone = tree.colour.varied(&rng, 0.2)
            leaves.blob(spot, SIMD3(repeating: size * 0.62), tone.scaled(0.5), lumps: 0.25, seed: UInt64(index + 3))
            leaves.leaves(spot, SIMD3(repeating: size), Foliage(count: 230, size: 0.085), tone, rng: &rng)
        }
    }
}
