// isokit: the decorations a player sets between the houses (#428, change add-decorations). Design canvas:
// https://claude.ai/artifact/1NdNNSzaDcbfudU23TC1Bm (look B).
import SceneKit

extension Recipes {
    static let decor: [Recipe] = (garden + street + decorCultures).map { CellFit.fitted($0, look: .shipped) }

    /// Paving, hedge and flower bed in the 16 shapes of their neighbours, and three trees.
    private static let garden: [Recipe] = (0 ..< 16).flatMap { mask in
        let joins = Joins(mask: mask)
        return [
            piece("decor-paving-c\(mask)", of: "decor-paving", heightPx: 48) { $0.paving(joins) },
            piece("decor-hedge-c\(mask)", of: "decor-hedge", heightPx: 64) { $0.hedge(joins) },
            piece("decor-bed-c\(mask)", of: "decor-bed", heightPx: 64) { $0.flowerBed(joins) }
        ]
    } + (0 ..< 3).map { shape in
        piece(shape == 0 ? "decor-tree" : "decor-tree-v\(shape)", of: "decor-tree", heightPx: 112) { $0.lindenTree(shape) }
    }

    /// Lamp, statue and fountain, and the bench facing +y and +x.
    private static let street: [Recipe] = [
        piece("decor-lamp", of: "decor-lamp", heightPx: 80) { $0.streetLamp() },
        piece("decor-bench-s", of: "decor-bench", heightPx: 48) { $0.bench(east: false) },
        piece("decor-bench-e", of: "decor-bench", heightPx: 48) { $0.bench(east: true) },
        piece("decor-statue", of: "decor-statue", heightPx: 96) { $0.statue() },
        Recipe(
            id: "decor-fountain", cell: SpriteCell(footprint: 2, heightPx: 128), constructionFrames: 0,
            operationalFrames: Fountain.frames, moving: MovingPart(name: "water") { $0.fountainWater(frame: $1) }, plot: nil
        ) { kit, _ in kit.fountain() }
    ]

    /// A decoration stands at once, on whatever ground is there: no stages and no plot.
    static func piece(
        _ id: String, of entry: String, heightPx: Int, _ body: @escaping (Builder) -> Void
    ) -> Recipe {
        Recipe(id: id, entry: entry, cell: SpriteCell(footprint: 1, heightPx: heightPx), constructionFrames: 0, plot: nil) { kit, _ in
            body(kit)
        }
    }
}

extension Builder {
    /// Limestone slabs in rows of half a metre, so the joints run on from tile to tile, with a kerb on
    /// the open sides only. In winter the slabs are swept, and snow stays in the joints and on the kerb.
    func paving(_ joins: Joins) {
        var rng = rng(CGFloat(joins.mask), 2, 7)
        let inset: Float = 0.22
        let west: Float = joins.west ? 0 : inset, north: Float = joins.north ? 0 : inset
        let east: Float = joins.east ? 4 : 4 - inset, south: Float = joins.south ? 4 : 4 - inset
        var mesh = Mesh()
        mesh.box([west, -0.05, north], [east, 0, south], bevel: 0.01, Tone.mortar.scaled(0.9))
        slabs(across: west ... east, deep: north ... south, &rng)
        func kerb(_ low: SIMD3<Float>, _ high: SIMD3<Float>) {
            mesh.box(low, high, bevel: 0.03, DecorTone.stone.varied(&rng, 0.15))
        }
        for part in 0 ..< 4 {
            let from = Float(part) + 0.01, to = Float(part + 1) - 0.01
            if !joins.north { kerb([max(from, west), 0, north - 0.02], [min(to, east), 0.07, north + 0.2]) }
            if !joins.south { kerb([max(from, west), 0, south - 0.2], [min(to, east), 0.07, south + 0.02]) }
            if !joins.west { kerb([west - 0.02, 0, max(from, north)], [west + 0.2, 0.07, min(to, south)]) }
            if !joins.east { kerb([east - 0.2, 0, max(from, north)], [east + 0.02, 0.07, min(to, south)]) }
        }
        put(mesh, .stone)
    }

    private func slabs(across: ClosedRange<Float>, deep: ClosedRange<Float>, _ rng: inout Rng) {
        var mesh = Mesh()
        let swept = Snow.isFalling, joint: Float = swept ? 0.028 : 0.012
        for row in 0 ..< 8 {
            let near = max(deep.lowerBound, Float(row) * 0.5), far = min(deep.upperBound, Float(row + 1) * 0.5)
            guard far - near > 0.08 else { continue }
            // Every other row has a slab that runs on into the next tile: both halves take the row's own tone.
            var shared = self.rng(CGFloat(row), 5, 1)
            let running = tone(&shared)
            for left in stride(from: row % 2 == 0 ? Float(0) : -0.5, to: 4, by: 1) {
                let from = max(across.lowerBound, left), to = min(across.upperBound, left + 1)
                guard to - from > 0.08 else { continue }
                let own = tone(&rng), runsOn = (left < 0 && from == 0) || (left + 1 > 4 && to == 4)
                let slab = Slab(
                    across: (left < from ? from : from + joint) ... (left + 1 > to ? to : to - joint),
                    rise: (near + joint) ... (far - joint),
                    depth: -0.02 ... (runsOn ? 0.027 : 0.02 + Float(rng.next()) * 0.014),
                    bevel: 0.022
                )
                mesh.slab(.ground(0), slab, runsOn ? running : own)
            }
        }
        put(mesh, .stone, snow: swept ? .dusted : .settles)
    }

    private func tone(_ rng: inout Rng) -> RGB {
        (Snow.isFalling ? DecorTone.swept : DecorTone.slab).varied(&rng, 0.3)
    }

    /// A clipped box hedge. A ball marks an end, a corner or a crossing; a straight run stays plain.
    func hedge(_ joins: Joins) {
        var leaves = Mesh()
        var rng = rng(CGFloat(joins.mask), 5, 3)
        let high: Float = 0.5, thick: Float = 0.4
        // Half a clump past the border on either side, so neither the leaves nor the shadow thin out there.
        let arm: [Float] = [0.25, 0.75, 1.25, 1.75]
        let along = (joins.east ? arm : []) + (joins.west ? arm.map { -$0 } : []) + (joins.mask == 0 ? [-0.75, -0.25, 0.25, 0.75] : [])
        let deep = (joins.south ? arm : []) + (joins.north ? arm.map { -$0 } : [])
        for step in along.map({ SIMD3($0, 0, 0) }) + deep.map({ SIMD3(0, 0, $0) }) {
            clump([2, high + 0.02, 2] + step, [thick * 1.2, high * 1.05, thick * 1.2], DecorTone.box, &rng, &leaves)
        }
        let straight = joins.mask == 5 || joins.mask == 10
        if !straight {
            let ball = SIMD3<Float>(repeating: 0.42)
            for lift in 0 ..< 5 {
                let angle = Float(lift) * 1.26
                let spot = SIMD3(2 + cos(angle) * 0.2, high * 2 + 0.36, 2 + sin(angle) * 0.2)
                leaves.leaves(spot, ball, Foliage(count: 130, size: 0.05), DecorTone.box.scaled(1.1), rng: &rng)
            }
            leaves.blob([2, high * 2 + 0.34, 2], ball, DecorTone.box.scaled(0.45), seed: 3)
        }
        put(leaves, .leaf)
    }

    /// Flowers in bands of one colour, which read as a garden from far away; a full mix turns to noise.
    func flowerBed(_ joins: Joins) {
        var rng = rng(CGFloat(joins.mask) + 1, 9, 4)
        var stone = Mesh(), earth = Mesh(), plants = Plants(evergreen: 0.3)
        let inset: Float = 0.45, step: Float = 0.46
        let west: Float = joins.west ? 0 : inset, north: Float = joins.north ? 0 : inset
        let east: Float = joins.east ? 4 : 4 - inset, south: Float = joins.south ? 4 : 4 - inset
        earth.box([west, -0.02, north], [east, 0.12, south], bevel: 0.03, RGB(0.30, 0.22, 0.15))
        func edge(_ from: SIMD3<Float>, _ to: SIMD3<Float>) {
            let count = max(1, Int(simd_length(to - from) / 0.34))
            for index in 0 ..< count {
                let spot = from + (to - from) * ((Float(index) + 0.5) / Float(count)) + [0, 0.1, 0]
                stone.blob(spot, [0.19, 0.15, 0.17], DecorTone.stone.varied(&rng, 0.25), lumps: 0.2, seed: UInt64(index + 5))
            }
        }
        if !joins.north { edge([west, 0, north], [east, 0, north]) }
        if !joins.south { edge([west, 0, south], [east, 0, south]) }
        if !joins.west { edge([west, 0, north], [west, 0, south]) }
        if !joins.east { edge([east, 0, north], [east, 0, south]) }
        let bands = [Dressing.coral, Dressing.butter, Dressing.white]
        for (row, deep) in stride(from: north + 0.3, through: south - 0.25, by: step).enumerated() {
            for across in stride(from: west + 0.3, through: east - 0.25, by: step) {
                let spot = SIMD3(across + Float(rng.jitter(0.14)), 0.12, deep + Float(rng.jitter(0.14)))
                flowers(spot, height: 0.38 + 0.16 * Float(rng.next()), bands[(row / 2) % bands.count], &rng, &plants)
            }
        }
        put(earth, .earth)
        put(stone, .stone)
        put(plants)
    }

    /// A young linden in a ring of stones with white flowers at its foot, a little larger with each `shape`.
    func lindenTree(_ shape: Int) {
        var rng = rng(CGFloat(shape + 1), 3, 8)
        let foot = SIMD3<Float>(2, 0, 2), size = 0.95 + Float(shape) * 0.05, clumps = 7
        broadleaf(Broadleaf(foot: foot, height: 5.6 * size, crown: 1.75 * size, colour: DecorTone.linden, seed: shape + 1))
        var stone = Mesh(), earth = Mesh(), plants = Plants()
        earth.blob(foot + [0, 0.02, 0], [0.92, 0.09, 0.92], RGB(0.33, 0.25, 0.17), lumps: 0.03, seed: 2)
        ring(foot, Rim(radius: 1.0, thick: 0.2, height: 0.14, stones: 16), DecorTone.stone, &stone)
        for index in 0 ..< clumps {
            let angle = Float(index) / Float(clumps) * 2 * .pi, reach: Float = 0.62
            flowers(foot + [cos(angle) * reach, 0.08, sin(angle) * reach], height: 0.22, Dressing.white, &rng, &plants)
        }
        put(earth, .earth)
        put(stone, .stone)
        put(plants)
    }
}
