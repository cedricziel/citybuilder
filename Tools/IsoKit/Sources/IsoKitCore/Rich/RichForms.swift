// Domes, heaps, towers, columns, water and ruins where the classic look paints one smooth solid. Each
// is picked by the shape and finish a recipe already uses, and built in that shape's own coordinates.
import AppKit
import SceneKit

extension Builder {
    /// The richer form of a solid a recipe adds, or nil where it has none.
    func richForm(_ geometry: SCNGeometry, _ material: SCNMaterial) -> SCNGeometry? {
        let colour = material.diffuse.contents as? NSColor
        func made(of finish: Finish) -> Bool {
            material.name == Finish.namePrefix + "\(finish)"
        }
        switch geometry {
        case let ball as SCNSphere:
            let radius = Float(ball.radius)
            if colour == Events.ash { return debris(radius) }
            if radius < 0.75 { return nil }
            if made(of: .brick) { return dome(radius, Tone.brick, finial: false) }
            if made(of: .plasterPale) { return dome(radius, RGB(0.90, 0.87, 0.80), finial: true) }
            if colour == Trade.blueTile { return dome(radius, RGB(Trade.blueTile), finial: true) }
            return nil
        case let cone as SCNCone:
            return richCone(cone, colour, rubble: made(of: .rubble), thatch: made(of: .thatch))
        case let tube as SCNCylinder:
            if colour == Civic.pond { return water(Float(tube.radius), Float(tube.height)) }
            if colour == Civic.travertine, tube.height >= 2 { return column(Float(tube.radius), Float(tube.height)) }
            return nil
        case let box as SCNBox where colour == Events.ink:
            return charred([Float(box.width), Float(box.height), Float(box.length)])
        default:
            return nil
        }
    }

    private func richCone(_ cone: SCNCone, _ colour: NSColor?, rubble: Bool, thatch: Bool) -> SCNGeometry? {
        let foot = Float(cone.bottomRadius), top = Float(cone.topRadius), height = Float(cone.height)
        if rubble, height >= 3 { return stoneDrum(foot: foot, top: top, height: height) }
        if thatch, foot >= 1 { return thatchCone(foot: foot, height: height) }
        // A squat cone is a heap of something.
        guard top <= 0.45, foot >= 0.7, height <= 1.7 else { return nil }
        if rubble { return heap(foot: foot, top: top, height: height, Tone.rubble) }
        guard let colour, !RGB(colour).isFoliage else { return nil }
        return heap(foot: foot, top: top, height: height, RGB(colour))
    }

    /// Lumps over a dark core; turf is laid as broad flat sods.
    private func heap(foot: Float, top: Float, height: Float, _ tone: RGB) -> SCNGeometry {
        var rng = rng(CGFloat(foot), CGFloat(height), 4)
        var mesh = Mesh()
        let turf = tone.green >= tone.red
        mesh.rod(
            [0, -height / 2, 0], [0, height / 2 - 0.05, 0], Rod(radius: foot * 0.88, tip: top * 0.8, sides: 14), tone.scaled(0.6)
        )
        let lump: Float = turf ? 0.24 : min(0.13, foot * 0.13)
        for index in 0 ..< Int((foot + top) * height * (turf ? 60 : 130)) {
            // More lumps low down, where the heap is wider.
            let up = Float(pow(rng.next(), 1.4)), angle = Float(rng.next()) * 2 * .pi
            let reach = (foot + (top - foot) * up) * (0.9 + 0.1 * Float(rng.next()))
            let size = lump * (0.6 + 0.7 * Float(rng.next()))
            let green = turf && rng.next() < 0.25
            let shade = green ? RGB(0.24, 0.27, 0.14) : turf ? Tone.earth.scaled(0.62) : tone
            mesh.blob(
                [cos(angle) * reach, (up - 0.5) * height, sin(angle) * reach],
                [size, size * (turf ? 0.32 : 0.75), size], shade.varied(&rng, turf ? 0.22 : 0.35), lumps: 0.35, seed: UInt64(index)
            )
        }
        return mesh.geometry(turf ? .earth : .stone)
    }

    /// Glazed tiles, plaster or brick laid in rings, with ribs and a finial on a roof dome.
    private func dome(_ radius: Float, _ tone: RGB, finial: Bool) -> SCNGeometry {
        var rng = rng(CGFloat(radius), tone.blue, 6)
        var mesh = Mesh()
        mesh.blob(.zero, SIMD3(repeating: radius * 0.93), tone.scaled(0.6), lumps: 0, seed: 1)
        let rings = max(5, Int(radius * 1.7 / 0.2))
        func point(_ phi: Float, _ theta: Float, _ out: Float) -> SIMD3<Float> {
            SIMD3(sin(phi) * cos(theta), cos(phi), sin(phi) * sin(theta)) * out
        }
        // Down to a little under the equator: lower is inside the roof.
        for ring in 0 ..< rings {
            let upper = Float(ring) / Float(rings) * 0.58 * .pi, lower = Float(ring + 1) / Float(rings) * 0.58 * .pi
            let count = max(6, Int(2 * .pi * radius * sin(lower) / 0.24))
            let turn = 2 * Float.pi / Float(count), shift = turn * Float(rng.next())
            for tile in 0 ..< count {
                let from = shift + Float(tile) * turn + turn * 0.04, to = shift + Float(tile + 1) * turn - turn * 0.04
                let corners = [
                    point(upper, from, radius * 0.975), point(upper, to, radius * 0.975),
                    point(lower, to, radius), point(lower, from, radius)
                ]
                let colour = Mesh.linear(tone.varied(&rng, 0.22))
                let normal = simd_normalize(corners.reduce(.zero, +))
                mesh.tri([corners[0], corners[1], corners[2]], colour, normal: normal)
                mesh.tri([corners[0], corners[2], corners[3]], colour, normal: normal)
            }
        }
        guard finial else { return mesh.geometry(.stone) }
        for rib in 0 ..< 8 {
            let theta = Float(rib) * .pi / 4 + .pi / 8
            for step in 0 ..< 6 {
                let from = Float(step) / 6 * 0.55 * .pi, to = Float(step + 1) / 6 * 0.55 * .pi
                mesh.rod(point(from, theta, radius), point(to, theta, radius), Rod(radius: 0.03, sides: 5), Tone.ashlar.scaled(1.1))
            }
        }
        let gold = RGB(0.86, 0.66, 0.22)
        mesh.rod([0, radius * 0.96, 0], [0, radius + 0.36, 0], Rod(radius: 0.035, sides: 6), gold)
        mesh.blob([0, radius + 0.1, 0], [0.11, 0.09, 0.11], gold, lumps: 0, seed: 2)
        mesh.blob([0, radius + 0.36, 0], [0.06, 0.07, 0.06], gold, lumps: 0, seed: 3)
        return mesh.geometry(.stone)
    }

    /// A round tower of coursed stones, relief set into the cone so doors and windows stay in front.
    private func stoneDrum(foot: Float, top: Float, height: Float) -> SCNGeometry {
        var rng = rng(CGFloat(foot), CGFloat(height), 8)
        var mesh = Mesh()
        mesh.rod([0, -height / 2, 0], [0, height / 2, 0], Rod(radius: foot - 0.05, tip: top - 0.05, sides: 28), Tone.mortar)
        let rows = Int((height / 0.26).rounded()), course = height / Float(rows)
        for row in 0 ..< rows {
            let radius = foot + (top - foot) * (Float(row) + 0.5) / Float(rows)
            let lean = (top - foot) / height
            let count = max(8, Int(2 * .pi * radius / 0.44)), turn = 2 * Float.pi / Float(count)
            let shift = turn * Float(rng.next())
            for stone in 0 ..< count {
                let angle = shift + Float(stone) * turn
                let out = SIMD3<Float>(cos(angle), 0, sin(angle))
                let frame = Frame(
                    origin: out * radius + [0, -height / 2 + Float(row) * course, 0],
                    along: [sin(angle), 0, -cos(angle)],
                    up: simd_normalize(SIMD3<Float>(0, 1, 0) + out * lean), out: out
                )
                let half = radius * turn / 2 - 0.012
                let slab = Slab(
                    across: -half ... half, rise: -course / 2 + course * 0.5 + 0.008 ... course * 1.5 - course * 0.5 - 0.008,
                    depth: -0.07 ... -Float(rng.next()) * 0.02, bevel: 0.022
                )
                mesh.slab(frame, slab, Tone.rubble.scaled(1.1).varied(&rng, 0.3))
            }
        }
        return mesh.geometry(.stone)
    }

    /// Overlapping skirts of straw bundles, tied off at the tip.
    private func thatchCone(foot: Float, height: Float) -> SCNGeometry {
        var rng = rng(CGFloat(foot), CGFloat(height), 10)
        var mesh = Mesh()
        mesh.rod([0, -height / 2, 0], [0, height / 2 - 0.1, 0], Rod(radius: foot * 0.9, tip: 0.03, sides: 24), Tone.oldStraw.scaled(0.7))
        let skirts = 5
        for skirt in 0 ..< skirts {
            let low = Float(skirt) / Float(skirts), high = min(1, low + 1.5 / Float(skirts))
            let wide = foot * (1 - low) + 0.04, narrow = foot * (1 - high) + 0.02
            let count = max(14, Int(2 * .pi * wide / 0.075))
            for bundle in 0 ..< count {
                let angle = (Float(bundle) + Float(rng.next()) * 0.6) / Float(count) * 2 * .pi
                let out = SIMD3<Float>(cos(angle), 0, sin(angle))
                let start = out * narrow + [0, (high - 0.5) * height, 0]
                let end = out * (wide + Float(rng.next()) * 0.04) + [0, (low - 0.5) * height - Float(rng.next()) * 0.06, 0]
                let shade = skirt == 0 ? Tone.oldStraw : Tone.thatch
                mesh.rod(start, end, Rod(radius: 0.035, sides: 4), shade.varied(&rng, 0.3))
            }
        }
        mesh.blob([0, height / 2 - 0.08, 0], [0.13, 0.16, 0.13], Tone.oldStraw, lumps: 0.2, seed: 5)
        return mesh.geometry(.straw)
    }

    /// A fluted shaft on a base block, under a square capital.
    private func column(_ radius: Float, _ height: Float) -> SCNGeometry {
        var mesh = Mesh()
        let tone = RGB(Civic.travertine), half = height / 2, block = radius * 1.25
        mesh.box([-block, -half, -block], [block, -half + 0.16, block], bevel: 0.03, tone.scaled(0.92))
        mesh.box([-block, half - 0.14, -block], [block, half, block], bevel: 0.025, tone)
        mesh.rod([0, half - 0.3, 0], [0, half - 0.13, 0], Rod(radius: radius * 0.85, tip: radius * 1.2, sides: 14), tone)
        let low = -half + 0.14, high = half - 0.28
        mesh.rod([0, low, 0], [0, high, 0], Rod(radius: radius * 0.84, tip: radius * 0.72, sides: 14), tone.scaled(0.8))
        for flute in 0 ..< 12 {
            let angle = Float(flute) * .pi / 6
            let out = SIMD3<Float>(cos(angle), 0, sin(angle))
            mesh.rod(
                out * radius * 0.82 + [0, low, 0], out * radius * 0.7 + [0, high, 0],
                Rod(radius: radius * 0.14, tip: radius * 0.12, sides: 5), tone
            )
        }
        return mesh.geometry(.stone)
    }

    /// Still water with ripples; a shallow garden pond also gets its stone edge and lily pads.
    /// A roof pool in winter: pale ice inside a darker rim, with one crack.
    func frozenPool(_ lo: SCNVector3, _ hi: SCNVector3, under node: SCNNode) {
        let low = lo.simd, high = hi.simd, top = high.y
        var mesh = Mesh()
        mesh.box(low, high, bevel: 0.01, RGB(0.23, 0.36, 0.52))
        let inner: [SIMD3<Float>] = [
            [low.x + 0.1, top + 0.003, high.z - 0.1], [high.x - 0.1, top + 0.003, high.z - 0.1],
            [high.x - 0.1, top + 0.003, low.z + 0.1], [low.x + 0.1, top + 0.003, low.z + 0.1]
        ]
        mesh.quad(inner, Mesh.linear(RGB(0.40, 0.55, 0.70)), normal: [0, 1, 0])
        let crack = [(0.2, 0.05), (0.42, 0.4), (0.38, 0.62), (0.6, 0.95)].map { share -> SIMD3<Float> in
            [low.x + (high.x - low.x) * Float(share.0), top + 0.006, low.z + (high.z - low.z) * Float(share.1)]
        }
        for (from, to) in zip(crack, crack.dropFirst()) {
            let across = simd_normalize(simd_cross(to - from, [0, 1, 0])) * 0.022
            mesh.quad([from - across, to - across, to + across, from + across], Mesh.linear(RGB(0.20, 0.32, 0.48)), normal: [0, 1, 0])
        }
        mesh.uvs = mesh.uvs.map { _ in [0, Snow.bare] }
        put(mesh, .cloth, under: node)
    }

    private func water(_ radius: Float, _ height: Float) -> SCNGeometry {
        if Snow.isFalling { return ice(radius, height) }
        var rng = rng(CGFloat(radius), CGFloat(height), 12)
        var mesh = Mesh()
        let tone = RGB(Civic.pond), top = height / 2
        func point(_ angle: Float, _ reach: Float, _ lift: Float) -> SIMD3<Float> {
            [cos(angle) * reach, top + lift, sin(angle) * reach]
        }
        let sides = 32
        let bands: [(Float, CGFloat)] = [(0.3, 0.75), (0.34, 1.25), (0.55, 0.85), (0.59, 1.3), (0.82, 1.0), (1, 1.2)]
        var inner: Float = 0
        for (outer, shade) in bands {
            for side in 0 ..< sides {
                let from = Float(side) / Float(sides) * 2 * .pi, to = Float(side + 1) / Float(sides) * 2 * .pi
                mesh.quad(
                    [
                        point(from, inner * radius, 0),
                        point(to, inner * radius, 0),
                        point(to, outer * radius, 0),
                        point(from, outer * radius, 0)
                    ],
                    Mesh.linear(tone.scaled(shade)), normal: [0, 1, 0]
                )
            }
            inner = outer
        }
        guard height <= 0.15 else { return mesh.geometry(.cloth) }
        let stones = Int(2 * .pi * radius / 0.27)
        for index in 0 ..< stones {
            let angle = Float(index) / Float(stones) * 2 * .pi, size = 0.12 + 0.07 * Float(rng.next())
            mesh.blob(
                point(angle, radius + 0.03, 0),
                [size, size * 0.65, size],
                Tone.rock.scaled(1.25).varied(&rng, 0.3),
                lumps: 0.25,
                seed: UInt64(index)
            )
        }
        for index in 0 ..< 5 {
            let spot = point(Float(rng.next()) * 2 * .pi, radius * (0.3 + 0.45 * Float(rng.next())), 0.015)
            mesh.blob(spot, [0.14, 0.012, 0.14], RGB(0.26, 0.44, 0.18).varied(&rng, 0.25), lumps: 0.15, seed: UInt64(index + 40))
            if index % 3 == 0 { mesh.blob(spot + [0, 0.04, 0], [0.05, 0.035, 0.05], RGB(0.92, 0.62, 0.68), lumps: 0.3, seed: 6) }
        }
        return mesh.geometry(.cloth)
    }

    /// The pond frozen over: pale blue ice, darker round its rim, with a crack across it.
    private func ice(_ radius: Float, _ height: Float) -> SCNGeometry {
        var rng = rng(CGFloat(radius), CGFloat(height), 12)
        var mesh = Mesh()
        let top = height / 2, sides = 32
        func point(_ angle: Float, _ reach: Float, _ lift: Float = 0) -> SIMD3<Float> {
            [cos(angle) * reach, top + lift, sin(angle) * reach]
        }
        let bands: [(Float, RGB)] = [(0.55, RGB(0.40, 0.55, 0.70)), (0.84, RGB(0.35, 0.50, 0.66)), (1, RGB(0.23, 0.36, 0.52))]
        var inner: Float = 0
        for (outer, tone) in bands {
            for side in 0 ..< sides {
                let from = Float(side) / Float(sides) * 2 * .pi, to = Float(side + 1) / Float(sides) * 2 * .pi
                let corners = [
                    point(from, inner * radius), point(to, inner * radius), point(to, outer * radius), point(from, outer * radius)
                ]
                mesh.quad(corners, Mesh.linear(tone), normal: [0, 1, 0])
            }
            inner = outer
        }
        let crack = [(0.3, 0.9), (0.9, 0.45), (2.4, 0.12), (3.5, 0.5), (3.9, 0.92)].map {
            point(Float($0.0), Float($0.1) * radius, 0.004)
        }
        for (from, to) in zip(crack, crack.dropFirst()) {
            let across = simd_normalize(simd_cross(to - from, [0, 1, 0])) * 0.022
            mesh.quad([from - across, to - across, to + across, from + across], Mesh.linear(RGB(0.20, 0.32, 0.48)), normal: [0, 1, 0])
        }
        mesh.uvs = mesh.uvs.map { _ in [0, Snow.bare] }
        if height <= 0.15 {
            for index in 0 ..< Int(2 * .pi * radius / 0.27) {
                let angle = Float(index) / Float(Int(2 * .pi * radius / 0.27)) * 2 * .pi, size = 0.12 + 0.07 * Float(rng.next())
                mesh.blob(
                    point(angle, radius + 0.03), [size, size * 0.65, size], Tone.rock.scaled(1.25).varied(&rng, 0.3),
                    lumps: 0.25, seed: UInt64(index)
                )
            }
        }
        return mesh.geometry(.cloth)
    }

    /// Fallen stones, burnt ends and ash where a ruin had a smooth mound.
    private func debris(_ radius: Float) -> SCNGeometry {
        var rng = rng(CGFloat(radius), 1, 14)
        var mesh = Mesh()
        for index in 0 ..< Int(radius * 60) {
            let angle = Float(rng.next()) * 2 * .pi, reach = radius * Float(rng.next()).squareRoot()
            let spot = SIMD3(cos(angle) * reach, (1 - reach / radius) * radius * 0.4 * Float(rng.next()), sin(angle) * reach)
            let size = 0.05 + 0.1 * Float(rng.next())
            if index % 5 == 0 {
                let along = SIMD3(Float(rng.jitter(1)), Float(rng.jitter(0.4)), Float(rng.jitter(1))) * 0.8
                mesh.rod(spot, spot + along + [0.05, 0, 0], Rod(radius: 0.045, sides: 5), RGB(0.16, 0.11, 0.08))
            } else {
                let tone = index % 3 == 0 ? Tone.brick.scaled(0.7) : index % 2 == 0 ? Tone.rubble : RGB(0.30, 0.28, 0.26)
                mesh.blob(spot, [size, size * 1.6, size], tone.varied(&rng, 0.3), lumps: 0.4, seed: UInt64(index))
            }
        }
        return mesh.geometry(.stone)
    }

    /// A burnt timber of `size` about its centre: cracked char, ash flecks and a broken top.
    func charred(_ size: SIMD3<Float>) -> SCNGeometry {
        var rng = rng(CGFloat(size.x), CGFloat(size.y), CGFloat(size.z))
        var mesh = Mesh()
        let half = size / 2, wood = RGB(0.18, 0.155, 0.14)
        mesh.box(-half, half, bevel: 0.025, wood.varied(&rng, 0.2))
        for _ in 0 ..< Int(max(size.x, size.y, size.z) * 7) {
            let spot = SIMD3(Float(rng.jitter(1)), Float(rng.jitter(1)), Float(rng.jitter(1))) * half
            let tone = rng.next() < 0.45 ? RGB(0.46, 0.44, 0.42) : RGB(0.07, 0.06, 0.055)
            mesh.blob(spot, simd_min(half * 1.15, SIMD3(repeating: 0.09)), tone, lumps: 0.4, seed: UInt64(rng.next() * 1000))
        }
        if size.y > size.x * 3 { // An upright: splinters on the break.
            for _ in 0 ..< 3 {
                let at = SIMD3(Float(rng.jitter(1)) * half.x, half.y - 0.02, Float(rng.jitter(1)) * half.z)
                mesh.rod(at, at + [0, 0.12 + 0.2 * Float(rng.next()), 0], Rod(radius: half.x * 0.45, tip: 0.004, sides: 4), wood)
            }
        }
        return mesh.geometry(.wood)
    }
}
