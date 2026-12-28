// Walls with real courses, boards and bevels. Relief ends at the block's own face, so whatever a recipe
// or a part puts on a wall stays in front of it.
import AppKit
import SceneKit

/// How one kind of masonry is laid.
private struct Masonry {
    let course: Float
    let length: Float
    let rough: Float

    static let ashlar = Masonry(course: 0.36, length: 0.72, rough: 0.012)
    static let rubble = Masonry(course: 0.2, length: 0.36, rough: 0.05)
    static let brick = Masonry(course: 0.11, length: 0.26, rough: 0.008)

    /// How far the proudest stone stands out from the mortar.
    var relief: Float {
        0.028 + rough
    }
}

extension Builder {
    func rng(_ x: CGFloat, _ y: CGFloat, _ depth: CGFloat) -> Rng {
        var rng = Rng(state: UInt64(abs(x * 7919 + y * 104_729 + depth * 1_299_709) * 10) &+ 5)
        _ = rng.next()
        _ = rng.next()
        return rng
    }

    /// Adds `mesh` under `parent` (the recipe's root by default); nil when it is empty.
    @discardableResult
    func put(_ mesh: Mesh, _ skin: Skin, faded: Bool = false, snow: SnowCover = .settles, under parent: SCNNode? = nil) -> SCNNode? {
        guard !mesh.points.isEmpty else { return nil }
        let node = SCNNode(geometry: mesh.geometry(walks ? .figure : skin, faded: faded, snow: snow))
        (parent ?? root).addChildNode(node)
        return node
    }

    /// `block` in the richer look: one node holding the block's meshes.
    func richBlock(_ lo: SCNVector3, _ hi: SCNVector3, _ finish: Finish) -> SCNNode {
        let node = SCNNode()
        root.addChildNode(node)
        let size = hi - lo
        if case let .paint(colour) = finish, colour == Events.ink {
            let burnt = SCNNode(geometry: charred([Float(size.x), Float(size.y), Float(size.z)]))
            burnt.position = lo + size * 0.5
            node.addChildNode(burnt)
        } else if case .tile = finish, size.y < 0.45, max(size.x, size.z) > 1 {
            tiledSlab(lo, hi, under: node)
        } else if Snow.isFalling, case let .paint(colour) = finish, colour == AgePalette.pool {
            frozenPool(lo, hi, under: node)
        } else if size.y < 0.3, size.x > 1.2, size.z > 1.2 {
            paving(lo, hi, finish, under: node)
        } else if case let .paint(colour) = finish, RGB(colour).isFoliage, size.y >= 0.4, min(size.x, size.z) < 0.5 {
            var mesh = Mesh()
            leafyBox((hi.simd - lo.simd) / 2, RGB(colour), &mesh, at: (lo.simd + hi.simd) / 2)
            put(mesh, .leaf, under: node)
        } else if case .wheat = finish, size.y >= 0.3 {
            stalks(lo, hi, under: node)
        } else if size.x > 0.9, size.z > 0.9 || size.y > 1.5, min(size.x, size.z) > 0.5 {
            wall(lo, hi, finish, under: node)
        } else {
            member(lo, hi, finish, under: node)
        }
        return node
    }

    private func wall(_ lo: SCNVector3, _ hi: SCNVector3, _ finish: Finish, under node: SCNNode) {
        let size = hi - lo
        let (tone, skin) = finish.relief
        var rng = rng(lo.x, lo.y + size.y, lo.z + size.x)
        var mesh = Mesh()
        var ledges = Mesh()
        // Pale painted stone (steps, a cella, a cornice) is cut and laid like ashlar.
        var dressed = false
        if case let .paint(colour) = finish { dressed = colour == Civic.travertine }
        switch dressed ? .ashlar : finish {
        case .ashlar: (mesh, ledges) = stones(lo, hi, dressed ? RGB(Civic.travertine) : tone, .ashlar, &rng)
        case .rubble: (mesh, ledges) = stones(lo, hi, tone, .rubble, &rng)
        case .brick: (mesh, ledges) = stones(lo, hi, tone, .brick, &rng)
        case .planks, .wood: mesh = boards(lo, hi, tone, &rng)
        case .thatch, .wheat: mesh.box(lo.simd, hi.simd, bevel: 0.05, tone)
        default: mesh.box(lo.simd, hi.simd, bevel: 0.03, tone)
        }
        let surface = dressed ? .stone : skin
        put(mesh, surface, under: node)
        put(ledges, surface, snow: .dusted, under: node)
        // A broad stone top (quay, flat roof) is paved, not one bare face.
        if surface == .stone, size.x > 1.2, size.z > 1.2 {
            paving(SCNVector3(lo.x, hi.y - 0.02, lo.z), hi, .ashlar, under: node)
        }
    }

    /// A chimney, post, beam or other small block.
    private func member(_ lo: SCNVector3, _ hi: SCNVector3, _ finish: Finish, under node: SCNNode) {
        let size = hi - lo
        let (tone, skin) = finish.relief
        var rng = rng(lo.x, lo.y + size.y, lo.z + size.x)
        var mesh = Mesh()
        var ledges = Mesh()
        if case .rubble = finish { // A chimney or pier: coursed on the two seen sides.
            (mesh, ledges) = stones(lo, hi, tone, Masonry(course: 0.2, length: 0.3, rough: 0.05), &rng)
        } else {
            mesh.box(lo.simd, hi.simd, bevel: 0.025, tone.varied(&rng, 0.12), seed: Float(rng.next()) * 9)
        }
        put(mesh, skin, under: node)
        put(ledges, skin, snow: .dusted, under: node)
    }

    private func sides(_ lo: SCNVector3, _ hi: SCNVector3, inset: Float) -> [(Frame, ClosedRange<Float>)] {
        [
            (.wall(.south(wallZ: hi.z - CGFloat(inset))), Float(lo.x) ... Float(hi.x) - inset),
            (.wall(.east(wallX: hi.x - CGFloat(inset))), Float(lo.z) ... Float(hi.z) - inset)
        ]
    }

    /// The core behind the courses or boards, set back by their depth on the two seen sides.
    private func core(_ lo: SCNVector3, _ hi: SCNVector3, inset: Float, _ colour: RGB, _ mesh: inout Mesh) {
        mesh.box(lo.simd, hi.simd - [inset, 0, inset], bevel: 0.01, colour)
    }

    /// The wall's stones. In winter those below its top course go to `ledges`, which hold little snow.
    private func stones(
        _ lo: SCNVector3, _ hi: SCNVector3, _ tone: RGB, _ masonry: Masonry, _ rng: inout Rng
    ) -> (face: Mesh, ledges: Mesh) {
        var mesh = Mesh(), ledges = Mesh()
        let inset = masonry.relief
        core(lo, hi, inset: inset, Tone.mortar, &mesh)
        let rows = max(1, Int((Float(hi.y - lo.y) / masonry.course).rounded()))
        let height = Float(hi.y - lo.y) / Float(rows)
        for (frame, extent) in sides(lo, hi, inset: inset) {
            for row in 0 ..< rows {
                let base = Float(lo.y) + Float(row) * height
                var at = extent.lowerBound
                var first = row % 2 == 0
                while at < extent.upperBound - 0.02 {
                    var end = at + masonry.length * (first ? 0.6 : 0.7 + 0.6 * Float(rng.next()))
                    first = false
                    // The last stone of the south face covers the corner, so no notch shows there.
                    if extent.upperBound - end < masonry.length * 0.35 { end = extent.upperBound + inset }
                    let sink = Float(rng.next()) * masonry.rough, gap: Float = 0.011
                    let shape = Slab(
                        across: span(at + gap, min(end, extent.upperBound + inset) - gap),
                        rise: span(base + gap, base + height - gap),
                        depth: 0 ... (inset - sink),
                        bevel: 0.022 + masonry.rough * 0.5
                    )
                    let stone = tone.varied(&rng, masonry.rough > 0.03 ? 0.36 : 0.2)
                    if Snow.isFalling, row < rows - 1 {
                        ledges.slab(frame, shape, stone)
                    } else {
                        mesh.slab(frame, shape, stone)
                    }
                    at = end
                }
            }
        }
        // Coping on the top edge of a free-standing block.
        let level = Float(hi.y) + 0.005
        let corners: [SIMD3<Float>] = [
            [Float(lo.x), level, Float(hi.z)], [Float(hi.x), level, Float(hi.z)],
            [Float(hi.x), level, Float(lo.z)], [Float(lo.x), level, Float(lo.z)]
        ]
        mesh.quad(corners, Mesh.linear(tone.scaled(0.9)))
        return (mesh, ledges)
    }

    private func boards(_ lo: SCNVector3, _ hi: SCNVector3, _ tone: RGB, _ rng: inout Rng) -> Mesh {
        var mesh = Mesh()
        let inset: Float = 0.055
        core(lo, hi, inset: inset, tone.scaled(0.45), &mesh)
        for (frame, extent) in sides(lo, hi, inset: inset) {
            var at = extent.lowerBound
            while at < extent.upperBound - 0.03 {
                var end = at + 0.17 + 0.1 * Float(rng.next())
                if extent.upperBound - end < 0.1 { end = extent.upperBound + inset }
                let shape = Slab(
                    across: span(at + 0.008, min(end, extent.upperBound + inset) - 0.008),
                    rise: span(Float(lo.y) + Float(rng.next()) * 0.04, Float(hi.y)),
                    depth: 0 ... (0.03 + Float(rng.next()) * 0.025),
                    bevel: 0.012,
                    seed: Float(rng.next()) * 40
                )
                mesh.slab(frame, shape, tone.varied(&rng, 0.3))
                at = end
            }
        }
        return mesh
    }

    func richOnFace(_ face: Face, _ rect: FaceRect, depth: CGFloat, finish: Finish, roll: CGFloat) {
        let (tone, skin) = finish.relief
        var rng = rng(rect.along * 3, rect.y * 5, rect.width + depth)
        var frame = Frame.wall(face)
        frame.origin = frame.at(Float(rect.along), Float(rect.y), 0)
        let turn = roll + (skin == .wood && rect.width + rect.height > 1.6 ? rng.jitter(0.012) : 0)
        let cosine = Float(cos(turn)), sine = Float(sin(turn))
        (frame.along, frame.up) = (frame.along * cosine + frame.up * sine, frame.up * cosine - frame.along * sine)
        var mesh = Mesh()
        let width = Float(rect.width) / 2, height = Float(rect.height) / 2
        let shape = Slab(
            across: -width ... width, rise: -height ... height, depth: 0 ... Float(depth), bevel: 0.02,
            grainAcross: width > height, seed: Float(rng.next()) * 50
        )
        mesh.slab(frame, shape, skin == .wood ? tone.varied(&rng, 0.2) : tone)
        put(mesh, skin)
    }

    /// An outcrop block as broken rock: its faces split and pushed about, each facet flat.
    func crag(_ size: SIMD3<Float>) -> SCNGeometry {
        var mesh = Mesh()
        let half = size / 2, step: Float = 0.45
        // Displacement depends on the point alone, so neighbouring faces stay joined.
        func shoved(_ point: SIMD3<Float>) -> SIMD3<Float> {
            func wave(_ seed: SIMD3<Float>) -> Float {
                let phase = simd_dot(point, seed)
                return sin(phase) * 0.6 + sin(phase * 2.3 + seed.x) * 0.4
            }
            return point + [wave([5.1, 2.3, 3.7]), wave([2.9, 6.1, 1.7]), wave([3.3, 1.9, 5.7])] * 0.2
        }
        var rng = rng(CGFloat(size.x), CGFloat(size.y), CGFloat(size.z))
        for face in Frame.boxFaces {
            let along = face.along, up = face.up, out = face.out
            let width = abs(simd_dot(size, along)), height = abs(simd_dot(size, up))
            let columns = max(2, Int(width / step)), rows = max(2, Int(height / step))
            func corner(_ column: Int, _ row: Int) -> SIMD3<Float> {
                let flat = along * (Float(column) / Float(columns) - 0.5) * width + up * (Float(row) / Float(rows) - 0.5) * height
                var point = flat + out * abs(simd_dot(half, out))
                // Corners and edges are worn off.
                point *= 1 - 0.12 * Float((column % columns == 0 ? 1 : 0) + (row % rows == 0 ? 1 : 0))
                return shoved(point)
            }
            for column in 0 ..< columns {
                for row in 0 ..< rows {
                    let quad = [corner(column, row), corner(column + 1, row), corner(column + 1, row + 1), corner(column, row + 1)]
                    let tone = Tone.rock.varied(&rng, 0.25)
                    mesh.tri([quad[0], quad[1], quad[2]], Mesh.linear(tone))
                    mesh.tri([quad[0], quad[2], quad[3]], Mesh.linear(tone.varied(&rng, 0.18)))
                }
            }
        }
        return mesh.geometry(.stone)
    }

    /// Any shape a recipe adds itself: outcrop boxes become broken rock, green shapes leaves, and other
    /// painted shapes take a noisy skin.
    func richGeometry(_ geometry: SCNGeometry, _ material: SCNMaterial) -> SCNGeometry {
        let built = richForm(geometry, material) ?? richSoft(geometry, material) ?? richGoods(geometry, material)
        if let built { return built }
        if let box = geometry as? SCNBox, material.name == Finish.namePrefix + "\(Finish.rock)" {
            return crag([Float(box.width), Float(box.height), Float(box.length)])
        }
        guard material.lightingModel == .physicallyBased, !Finish.isPane(material),
              material.name?.hasPrefix(Finish.namePrefix + "paint") == true,
              let colour = material.diffuse.contents as? NSColor
        else {
            let painted = geometry.painted(material)
            // A pyramid roof and a porch's plank slab have no richer form, and would stay bare beside
            // the snowy roofs.
            let planks = painted is SCNBox && material.name == Finish.namePrefix + "\(Finish.planks)"
            let skin: Skin? = painted is SCNPyramid ? .tile : planks ? .wood : nil
            if let skin, let snowy = Skin.snowOnly(skin) {
                let roof = material.copy() as? SCNMaterial
                roof?.shaderModifiers = snowy
                painted.materials = roof.map { [$0] } ?? painted.materials
            }
            return painted
        }
        let tone = RGB(colour)
        if tone.isFoliage, let leafy = foliage(geometry, tone) { return leafy }
        let skinned = (walks ? Skin.figure : .cloth).material()
        skinned.diffuse.contents = colour
        return geometry.painted(skinned)
    }
}
