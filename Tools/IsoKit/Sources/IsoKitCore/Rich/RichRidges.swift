// Gable and hip roofs: the covered faces, gable ends, bargeboards, rafters and ridges.
import AppKit
import SceneKit

/// A gable roof's measures, in a frame that runs `along` the ridge and `across` it.
private struct GableLayout {
    let spec: RoofSpec
    let length: Float
    let depth: Float
    let rise: Float
    let eave: Float
    let over: Float
    /// How far below the eave line, and how far out from the ridge, the overhang ends.
    let drop: Float
    let out: Float
    private let mid: Float
    private let from: Float

    init(_ spec: RoofSpec) {
        self.spec = spec
        let alongX = spec.ridgeAlongX
        length = Float(alongX ? spec.hi.x - spec.lo.x : spec.hi.z - spec.lo.z)
        depth = Float(alongX ? spec.hi.z - spec.lo.z : spec.hi.x - spec.lo.x)
        rise = depth / 2 * Float(spec.tanPitch)
        eave = Float(spec.eave)
        over = Float(spec.overhang)
        drop = over * Float(sin(spec.pitchDegrees * .pi / 180))
        out = depth / 2 + over * Float(cos(spec.pitchDegrees * .pi / 180))
        mid = Float(alongX ? spec.lo.z + spec.hi.z : spec.lo.x + spec.hi.x) / 2
        from = Float(alongX ? spec.lo.x : spec.lo.z)
    }

    func at(_ along: Float, _ y: Float, _ across: Float) -> SIMD3<Float> {
        spec.ridgeAlongX ? [from + along, y, mid + across] : [mid + across, y, from + along]
    }

    /// The gable end the camera sees: +x, or +z when the ridge runs along z.
    var face: Face {
        spec.ridgeAlongX ? .east(wallX: spec.hi.x) : .south(wallZ: spec.hi.z)
    }

    var centre: Float {
        mid
    }
}

extension Builder {
    func richGableRoof(_ spec: RoofSpec) -> CGFloat {
        let roof = GableLayout(spec)
        for side in [Float(-1), 1] {
            let low = roof.eave - roof.drop + 0.06, high = roof.eave + roof.rise + 0.06
            cover(
                [
                    roof.at(-roof.over, low, side * roof.out), roof.at(roof.length + roof.over, low, side * roof.out),
                    roof.at(roof.length + roof.over, high, 0), roof.at(-roof.over, high, 0)
                ],
                spec.finish
            )
        }
        var rng = rng(spec.lo.x, spec.eave, spec.lo.z)
        gableEnds(roof, &rng)
        timbers(roof, &rng)
        if case .thatch = spec.finish {
            strawRidge(roof, &rng)
        } else {
            tileRidge(roof, &rng)
        }
        return spec.eave + CGFloat(roof.rise)
    }

    private func gableEnds(_ roof: GableLayout, _ rng: inout Rng) {
        let (tone, skin) = roof.spec.gableFinish.relief
        var gable = Mesh(), wood = Mesh()
        let normal: SIMD3<Float> = roof.spec.ridgeAlongX ? [1, 0, 0] : [0, 0, 1]
        for end in [Float(0.02), roof.length] {
            let corners = [
                roof.at(end, roof.eave - 0.02, -roof.depth / 2), roof.at(end, roof.eave - 0.02, roof.depth / 2),
                roof.at(end, roof.eave + roof.rise, 0)
            ]
            gable.tri(corners, Mesh.linear(tone), normal: normal)
        }
        let wall = Frame.wall(roof.face)
        if skin == .wood {
            var offset = -roof.depth / 2 + 0.02
            while offset < roof.depth / 2 - 0.05 {
                let wide = 0.17 + 0.08 * Float(rng.next())
                let high = (1 - abs(offset + wide / 2) / (roof.depth / 2)) * roof.rise
                if high > 0.1 {
                    let shape = Slab(
                        across: span(roof.centre + offset, roof.centre + offset + wide - 0.012),
                        rise: span(roof.eave - 0.02, roof.eave + high),
                        depth: 0 ... (0.03 + 0.02 * Float(rng.next())), bevel: 0.01, seed: Float(rng.next()) * 30
                    )
                    gable.slab(wall, shape, tone.varied(&rng, 0.3))
                }
                offset += wide
            }
        } else if skin == .plaster {
            framing(roof, wall, &rng, &wood)
        }
        put(gable, skin)
        put(wood, .wood)
    }

    /// Collar beam, king post and wall plate in a plastered gable triangle.
    private func framing(_ roof: GableLayout, _ wall: Frame, _ rng: inout Rng, _ wood: inout Mesh) {
        let mid = roof.centre, eave = roof.eave, depth = roof.depth
        let collar = Slab(
            across: span(mid - depth * 0.26, mid + depth * 0.26),
            rise: span(eave + roof.rise * 0.42, eave + roof.rise * 0.42 + 0.17), depth: 0 ... 0.08, bevel: 0.02, grainAcross: true
        )
        wood.slab(wall, collar, Tone.beam.varied(&rng, 0.2))
        let post = Slab(across: span(mid - 0.09, mid + 0.09), rise: span(eave, eave + roof.rise * 0.9), depth: 0 ... 0.075, bevel: 0.02)
        wood.slab(wall, post, Tone.beam.varied(&rng, 0.2))
        let plate = Slab(
            across: span(mid - depth / 2, mid + depth / 2), rise: span(eave - 0.1, eave + 0.08),
            depth: 0 ... 0.09, bevel: 0.02, grainAcross: true
        )
        wood.slab(wall, plate, Tone.beam.varied(&rng, 0.2))
    }

    /// Bargeboards and rafter ends carry the overhang.
    private func timbers(_ roof: GableLayout, _: inout Rng) {
        var wood = Mesh()
        for side in [Float(-1), 1] {
            let end = roof.length + roof.over - 0.06
            wood.rod(
                roof.at(end, roof.eave - roof.drop - 0.02, side * roof.out), roof.at(end, roof.eave + roof.rise - 0.02, 0),
                Rod(radius: 0.075, sides: 4, seed: 3), Tone.beam
            )
        }
        var rafter: Float = 0.2
        while rafter < roof.length {
            wood.rod(
                roof.at(rafter, roof.eave + 0.02, roof.depth / 2 - 0.05),
                roof.at(rafter, roof.eave - roof.drop - 0.01, roof.out - 0.08),
                Rod(radius: 0.055, sides: 4, seed: rafter), Tone.beam
            )
            rafter += 0.62
        }
        put(wood, .wood)
    }

    /// In winter a ridge takes the cooler line under a roof's top: all of it, or with `top` only
    /// the part just below that height.
    private func outline(_ mesh: inout Mesh, below top: Float? = nil) {
        guard Snow.isFalling else { return }
        for index in mesh.points.indices {
            mesh.uvs[index] = [top.map { 1 - ($0 - mesh.points[index].y) * 0.4 } ?? 1, Snow.roof]
        }
    }

    /// A wrapped straw ridge held by crossed hazel rods.
    private func strawRidge(_ roof: GableLayout, _ rng: inout Rng) {
        var ridge = Mesh(), wood = Mesh()
        let crest = roof.eave + roof.rise + 0.12, slope = Float(roof.spec.tanPitch)
        for side in [Float(-1), 1] {
            var at = -roof.over
            while at < roof.length + roof.over {
                let tone = Tone.thatch.scaled(0.86).varied(&rng, 0.3)
                let reach = 0.52 + Float(rng.jitter(0.08)) + 0.1 * abs(sin(at * 4.2))
                let corners = [
                    roof.at(at, crest + 0.30, side * 0.02), roof.at(at + 0.026, crest + 0.30, side * 0.02),
                    roof.at(at + 0.026 + Float(rng.jitter(0.04)), crest + 0.36 - reach * slope, side * reach),
                    roof.at(at + Float(rng.jitter(0.04)), crest + 0.36 - reach * slope, side * reach)
                ]
                let lean = roof.at(0, 1, side * slope) - roof.at(0, 0, 0) + [Float(rng.jitter(0.5)), 0, 0]
                ridge.quad(corners, Mesh.linear(tone), normal: simd_normalize(lean))
                at += 0.018
            }
            var peg = -roof.over + 0.1
            while peg < roof.length + roof.over - 0.4 {
                let high: Float = 0.12, low: Float = 0.46
                for (from, to) in [(peg, peg + 0.42), (peg + 0.42, peg)] {
                    wood.rod(
                        roof.at(from, crest + 0.40 - high * slope, side * high), roof.at(to, crest + 0.40 - low * slope, side * low),
                        Rod(radius: 0.014, sides: 4), Tone.pale.scaled(0.72)
                    )
                }
                peg += 0.42
            }
        }
        outline(&ridge, below: crest + 0.30)
        put(ridge, .straw)
        put(wood, .wood, snow: .dusted)
    }

    private func tileRidge(_ roof: GableLayout, _ rng: inout Rng) {
        var ridge = Mesh()
        let tone = roof.spec.finish.relief.tone, crest = roof.eave + roof.rise + 0.12
        var at = -roof.over
        while at < roof.length + roof.over - 0.05 {
            ridge.rod(
                roof.at(at, crest, 0), roof.at(min(roof.length + roof.over, at + 0.40), crest + 0.012, 0),
                Rod(radius: 0.12, tip: 0.135, sides: 10, cap: tone.scaled(0.5)), tone.varied(&rng, 0.3)
            )
            at += 0.38
        }
        outline(&ridge)
        put(ridge, .tile)
    }

    /// Hip faces, with capped ridges along each fold.
    func richHipRoof(_ faces: [[SCNVector3]], folds: [(SCNVector3, SCNVector3)], finish: Finish) {
        for face in faces {
            cover(face.map(\.simd), finish)
        }
        let tone = finish.relief.tone
        var caps = Mesh()
        var rng = rng(folds[0].0.x, folds[0].0.y, 7)
        for (from, to) in folds {
            let start = from.simd, end = to.simd, length = simd_length(end - start)
            guard length > 0.1 else { continue }
            let dir = (end - start) / length
            var at: Float = 0
            while at < length {
                caps.rod(
                    start + dir * at + [0, 0.06, 0], start + dir * min(length, at + 0.36) + [0, 0.07, 0],
                    Rod(radius: 0.095, tip: 0.08, cap: tone.scaled(0.5)), tone.varied(&rng, 0.3)
                )
                at += 0.33
            }
        }
        outline(&caps)
        put(caps, .tile)
    }
}
