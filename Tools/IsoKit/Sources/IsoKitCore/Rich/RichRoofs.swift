// Roof faces covered in courses of tiles, slates, boards or straw.
import AppKit
import SceneKit

/// One flat roof face in its own frame: `along` the eave and `up` the slope.
private struct Slope {
    let frame: Frame
    let outline: [SIMD2<Float>]
    let corners: [SIMD3<Float>]
    let normal: SIMD3<Float>

    var top: Float {
        outline.map(\.y).max() ?? 0
    }

    init(_ given: [SIMD3<Float>]) {
        var face = given
        var normal = simd_normalize(simd_cross(face[1] - face[0], face[2] - face[0]))
        if normal.y < 0 {
            face.reverse()
            normal = -normal
        }
        // The eave is the lowest edge; the frame climbs from it.
        let height = { (index: Int) in face[index].y + face[(index + 1) % face.count].y }
        let start = face.indices.min { height($0) < height($1) } ?? 0
        let origin = face[start], along = simd_normalize(face[(start + 1) % face.count] - origin)
        let frame = Frame(origin: origin, along: along, up: simd_cross(normal, along), out: normal)
        self.frame = frame
        self.normal = normal
        corners = face
        outline = face.map { SIMD2(simd_dot($0 - origin, frame.along), simd_dot($0 - origin, frame.up)) }
    }

    /// How far the face reaches across at height `rise` up the slope.
    func reach(_ rise: Float) -> ClosedRange<Float>? {
        var hits: [Float] = []
        for index in outline.indices {
            let from = outline[index], to = outline[(index + 1) % outline.count]
            guard abs(from.y - to.y) > 1e-5, rise >= min(from.y, to.y) - 1e-5, rise <= max(from.y, to.y) + 1e-5 else { continue }
            hits.append(from.x + (to.x - from.x) * (rise - from.y) / (to.y - from.y))
        }
        guard let lo = hits.min(), let hi = hits.max(), hi - lo > 0.02 else { return nil }
        return lo ... hi
    }
}

extension Builder {
    /// Covers a convex roof face with its finish's courses.
    func cover(_ given: [SIMD3<Float>], _ finish: Finish) {
        guard given.count >= 3 else { return }
        let slope = Slope(given)
        let origin = slope.frame.origin
        var rng = rng(CGFloat(origin.x + 40), CGFloat(origin.y + slope.top), CGFloat(origin.z + 40))
        let (tone, skin) = finish.relief
        var mesh = Mesh()
        for index in 1 ..< (slope.corners.count - 1) {
            let fan = [slope.corners[0], slope.corners[index], slope.corners[index + 1]]
            mesh.tri(fan, Mesh.linear(tone.scaled(0.4)), normal: slope.normal)
        }
        switch finish {
        case .thatch: thatch(slope.frame, top: slope.top, reach: slope.reach, &rng, &mesh)
        case .planks: roofBoards(slope, tone, &rng, &mesh)
        default: tiles(slope, tone, slate: skin == .tile && tone.blue > tone.red, &rng, &mesh)
        }
        if Snow.isFalling {
            for index in mesh.points.indices {
                mesh.uvs[index] = [simd_dot(mesh.points[index] - slope.frame.origin, slope.frame.up) / slope.top, Snow.roof]
            }
        }
        put(mesh, skin)
    }

    /// Boards running up the slope.
    private func roofBoards(_ slope: Slope, _ tone: RGB, _ rng: inout Rng, _ mesh: inout Mesh) {
        var at = slope.outline.map(\.x).min() ?? 0
        let end = slope.outline.map(\.x).max() ?? 0
        while at < end {
            let next = min(end, at + 0.2 + 0.06 * Float(rng.next()))
            let shape = Slab(
                across: span(at + 0.006, next - 0.006), rise: 0 ... slope.top, depth: 0 ... (0.03 + 0.02 * Float(rng.next())),
                bevel: 0.01, seed: Float(rng.next()) * 30
            )
            mesh.slab(slope.frame, shape, tone.varied(&rng, 0.3))
            at = next
        }
    }

    private func tiles(_ slope: Slope, _ tone: RGB, slate: Bool, _ rng: inout Rng, _ mesh: inout Mesh) {
        let rise: Float = slate ? 0.24 : 0.27, width: Float = slate ? 0.30 : 0.21, top = slope.top
        var row = 0
        while Float(row) * rise < top - 0.05 {
            let level = Float(row) * rise
            guard let extent = slope.reach(min(top, level + rise * 0.5)) else { break }
            var at = extent.lowerBound - (row % 2 == 0 ? 0 : width / 2)
            while at < extent.upperBound - 0.01 {
                let wide = width * (slate ? 0.75 + 0.5 * Float(rng.next()) : 1)
                let left = max(extent.lowerBound, at), right = min(extent.upperBound, at + wide)
                if right - left > 0.04 {
                    let slip = Float(rng.jitter(slate ? 0.03 : 0.022))
                    let odd = rng.next()
                    var colour = tone.varied(&rng, slate ? 0.22 : 0.3)
                    if odd > 0.94 { colour = colour.scaled(0.72) } else if odd < 0.04 { colour = colour.shifted(0.1) }
                    let shape = Slab(
                        across: span(left + 0.005, right - 0.005),
                        rise: span(min(top - 0.03, level - 0.05 + slip), min(top, level + rise + 0.03)),
                        depth: 0 ... (slate ? 0.022 : 0.04),
                        bevel: slate ? 0.006 : 0.02,
                        lift: (slate ? 0.03 : 0.055) + Float(rng.next()) * 0.012
                    )
                    mesh.slab(slope.frame, shape, colour)
                }
                at += wide
            }
            row += 1
        }
    }

    /// Straw laid in courses: thousands of bundles whose cut ends step down the slope.
    private func thatch(
        _ frame: Frame, top: Float, reach: (Float) -> ClosedRange<Float>?, _ rng: inout Rng, _ mesh: inout Mesh
    ) {
        let rise: Float = 0.42, thick: Float = 0.2
        for row in 0 ..< Int((top / rise).rounded(.up)) {
            let level = Float(row) * rise
            guard let extent = reach(min(top, level + 0.02)) else { break }
            let bed = Slab(
                across: extent, rise: span(level - (row == 0 ? 0.08 : 0), min(top, level + rise + 0.05)),
                depth: 0 ... thick * 0.9, bevel: 0.03, lift: 0.03
            )
            mesh.slab(frame, bed, Tone.thatch.scaled(0.72))
            for layer in 0 ..< 3 {
                var at = extent.lowerBound
                while at < extent.upperBound {
                    let length = rise * 0.95 + Float(rng.jitter(0.2)), lean = Float(rng.jitter(0.06))
                    let half = 0.007 + Float(rng.next()) * 0.008
                    // Each layer starts higher, so the surface is even and only the course's foot steps down.
                    let foot = level - 0.05 + Float(layer) * 0.15 + Float(rng.jitter(0.07)), head = min(top + 0.02, foot + length)
                    if head > foot + 0.03 {
                        let tone = Tone.thatch.varied(&rng, 0.34), out = thick + Float(rng.jitter(0.02))
                        let lift: Float = layer == 0 ? 0.035 : 0.02
                        let left = frame.at(at - half, foot, out + lift), right = frame.at(at + half, foot, out + lift)
                        let straw = [
                            left,
                            right,
                            frame.at(at + half + lean, head, out + 0.004),
                            frame.at(at - half + lean, head, out + 0.004)
                        ]
                        let normal = simd_normalize(frame.out + frame.along * Float(rng.jitter(0.7)) - frame.up * 0.1)
                        mesh.quad(straw, Mesh.linear(tone), normal: normal)
                        if layer == 0 {
                            let under = [frame.at(at - half, foot + 0.02, out - 0.12), frame.at(at + half, foot + 0.02, out - 0.12)]
                            mesh.quad(under + [right, left], Mesh.linear(tone.scaled(0.6)))
                        }
                    }
                    at += 0.017 + Float(rng.next()) * 0.008
                }
            }
        }
    }
}
