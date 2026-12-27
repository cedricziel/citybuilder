// Vertex-coloured meshes for the richer look, so every stone, tile and straw bundle is real geometry.
import AppKit
import SceneKit

/// A local frame: `along` a wall or eave, `up` the wall or slope, `out` of the surface.
struct Frame {
    var origin: SIMD3<Float>
    var along: SIMD3<Float>
    var up: SIMD3<Float>
    var out: SIMD3<Float>

    func at(_ across: Float, _ rise: Float, _ depth: Float) -> SIMD3<Float> {
        origin + along * across + up * rise + out * depth
    }

    /// The five faces of a box that can be seen (not the bottom), as frames about its centre.
    static let boxFaces: [Frame] = [
        ([1, 0, 0], [0, 1, 0], [0, 0, 1]), ([0, 0, 1], [0, 1, 0], [1, 0, 0]), ([1, 0, 0], [0, 0, 1], [0, 1, 0]),
        ([1, 0, 0], [0, 1, 0], [0, 0, -1]), ([0, 0, 1], [0, 1, 0], [-1, 0, 0])
    ].map { Frame(origin: .zero, along: $0.0, up: $0.1, out: $0.2) }

    static func wall(_ face: Face) -> Frame {
        switch face {
        case let .south(wallZ): Frame(origin: [0, 0, Float(wallZ)], along: [1, 0, 0], up: [0, 1, 0], out: [0, 0, 1])
        case let .east(wallX): Frame(origin: [Float(wallX), 0, 0], along: [0, 0, 1], up: [0, 1, 0], out: [1, 0, 0])
        }
    }

    /// Flat on the ground at height `level`: `along` runs +x and `up` runs +z.
    static func ground(_ level: CGFloat) -> Frame {
        Frame(origin: [0, Float(level), 0], along: [1, 0, 0], up: [0, 0, 1], out: [0, 1, 0])
    }
}

/// An ordered range; the sliver left at the end of a course can come out inverted.
func span(_ from: Float, _ to: Float) -> ClosedRange<Float> {
    min(from, to) ... max(from, to)
}

/// A slab lying on a frame: its extent and how its outer face is finished.
struct Slab {
    var across: ClosedRange<Float>
    var rise: ClosedRange<Float>
    var depth: ClosedRange<Float>
    var bevel: Float
    /// Raises the lower edge, as a lapped tile sits.
    var lift: Float = 0
    /// Runs the texture along the slab's width (boards on edge) rather than its height.
    var grainAcross = false
    /// Shifts the grain, so neighbouring boards differ.
    var seed: Float = 0
}

extension SCNVector3 {
    var simd: SIMD3<Float> {
        [Float(x), Float(y), Float(z)]
    }
}

struct Mesh {
    var points: [SIMD3<Float>] = []
    var normals: [SIMD3<Float>] = []
    var colours: [SIMD4<Float>] = []
    var uvs: [SIMD2<Float>] = []

    static func linear(_ colour: RGB, alpha: Float = 1) -> SIMD4<Float> {
        func lin(_ value: CGFloat) -> Float {
            pow(max(0, Float(value)), 2.2)
        }
        return [lin(colour.red), lin(colour.green), lin(colour.blue), alpha]
    }

    mutating func tri(_ corners: [SIMD3<Float>], _ colour: SIMD4<Float>, normal: SIMD3<Float>? = nil, uv: [SIMD2<Float>]? = nil) {
        let flat = simd_cross(corners[1] - corners[0], corners[2] - corners[0])
        guard simd_length_squared(flat) > 1e-14 else { return }
        let face = normal ?? simd_normalize(flat)
        // Double-sided materials flip a normal that points away from the winding, so make the two agree.
        let order = normal.map { simd_dot(flat, $0) < 0 } == true ? [0, 2, 1] : [0, 1, 2]
        points += order.map { corners[$0] }
        normals += [face, face, face]
        colours += [colour, colour, colour]
        uvs += uv.map { given in order.map { given[$0] } } ?? [[0, 0], [0, 0], [0, 0]]
    }

    /// The corners run counter-clockwise seen from outside.
    mutating func quad(_ corners: [SIMD3<Float>], _ colour: SIMD4<Float>, normal: SIMD3<Float>? = nil, uv: [SIMD2<Float>]? = nil) {
        for half in [[0, 1, 2], [0, 2, 3]] {
            tri(half.map { corners[$0] }, colour, normal: normal, uv: uv.map { given in half.map { given[$0] } })
        }
    }

    /// A slab lying on `frame`, its outer face bevelled so edges catch the light. Skips the hidden back.
    mutating func slab(_ frame: Frame, _ shape: Slab, _ colour: RGB) {
        let across = shape.across, rise = shape.rise
        let bevel = min(shape.bevel, (across.upperBound - across.lowerBound) * 0.3, (rise.upperBound - rise.lowerBound) * 0.3)
        let lip = min(bevel, shape.depth.upperBound - shape.depth.lowerBound)
        func ring(_ inset: Float, _ out: Float) -> [SIMD3<Float>] {
            [
                (across.lowerBound + inset, rise.lowerBound + inset, shape.lift),
                (across.upperBound - inset, rise.lowerBound + inset, shape.lift),
                (across.upperBound - inset, rise.upperBound - inset, 0),
                (across.lowerBound + inset, rise.upperBound - inset, 0)
            ].map { frame.at($0.0, $0.1, out + $0.2) }
        }
        let back = ring(0, shape.depth.lowerBound - shape.lift)
        let edge = ring(0, shape.depth.upperBound - lip)
        let face = ring(bevel, shape.depth.upperBound)
        let tint = Self.linear(colour)
        let width = across.upperBound - across.lowerBound, height = rise.upperBound - rise.lowerBound, seed = shape.seed
        let uv: [SIMD2<Float>] = shape.grainAcross
            ? [[seed, seed], [seed + width, seed], [seed + width, seed + height], [seed, seed + height]]
            : [[seed, seed], [seed, seed + width], [seed + height, seed + width], [seed + height, seed]]
        quad(face, tint, uv: uv)
        for index in 0 ..< 4 {
            let next = (index + 1) % 4
            let side = [uv[index], uv[next], uv[next], uv[index]]
            quad([edge[index], edge[next], face[next], face[index]], tint, uv: side)
            quad([back[index], back[next], edge[next], edge[index]], tint, uv: side)
        }
    }

    /// A free box between two corners, every face but the bottom drawn, edges bevelled.
    mutating func box(_ lo: SIMD3<Float>, _ hi: SIMD3<Float>, bevel: Float, _ colour: RGB, seed: Float = 0) {
        let mid = (lo + hi) / 2, half = (hi - lo) / 2
        for var face in Frame.boxFaces {
            let width = abs(simd_dot(half, face.along)), height = abs(simd_dot(half, face.up)), depth = abs(simd_dot(half, face.out))
            let shape = Slab(
                across: -width ... width, rise: -height ... height, depth: 0 ... depth, bevel: bevel,
                grainAcross: width > height, seed: seed
            )
            face.origin = mid
            slab(face, shape, colour)
        }
    }

    /// A round member from `start` to `end`: log, pole, straw, rope. `cap` colours the cut ends.
    mutating func rod(_ start: SIMD3<Float>, _ end: SIMD3<Float>, _ rod: Rod, _ colour: RGB) {
        let axis = simd_normalize(end - start)
        let side = simd_normalize(simd_cross(axis, abs(axis.y) > 0.9 ? [1, 0, 0] : [0, 1, 0]))
        let other = simd_cross(axis, side), tint = Self.linear(colour), length = simd_length(end - start)
        let tip = rod.tip ?? rod.radius
        for index in 0 ..< rod.sides {
            let turn0 = Float(index) / Float(rod.sides) * 2 * .pi, turn1 = Float(index + 1) / Float(rod.sides) * 2 * .pi
            let normal0 = side * cos(turn0) + other * sin(turn0), normal1 = side * cos(turn1) + other * sin(turn1)
            let first = points.count
            quad(
                [start + normal0 * rod.radius, start + normal1 * rod.radius, end + normal1 * tip, end + normal0 * tip], tint,
                uv: [
                    [rod.seed, turn0 * rod.radius], [rod.seed, turn1 * rod.radius],
                    [rod.seed + length, turn1 * rod.radius], [rod.seed + length, turn0 * rod.radius]
                ]
            )
            if points.count == first + 6 {
                normals.replaceSubrange(first ..< first + 6, with: [normal0, normal1, normal1, normal0, normal1, normal0])
            }
            if let cap = rod.cap {
                tri([end, end + normal0 * tip, end + normal1 * tip], Self.linear(cap), normal: axis)
                tri([start, start + normal1 * rod.radius, start + normal0 * rod.radius], Self.linear(cap), normal: -axis)
            }
        }
    }

    /// A lumpy ball: field stone, cabbage heart, sack.
    mutating func blob(_ centre: SIMD3<Float>, _ radius: SIMD3<Float>, _ colour: RGB, lumps: Float = 0.12, seed: UInt64) {
        let rings = 5, sides = 10
        var rng = Rng(state: seed)
        let grid = (0 ... rings).map { ring in
            (0 ..< sides).map { _ in 1 + Float(rng.jitter(1)) * lumps * (ring == 0 || ring == rings ? 0 : 1) }
        }
        func point(_ ring: Int, _ side: Int) -> SIMD3<Float> {
            let phi = Float(ring) / Float(rings) * .pi, theta = Float(side) / Float(sides) * 2 * .pi
            return centre + SIMD3(sin(phi) * cos(theta), cos(phi), sin(phi) * sin(theta)) * radius * grid[ring][side % sides]
        }
        let tint = Self.linear(colour)
        for ring in 0 ..< rings {
            for side in 0 ..< sides {
                let first = points.count
                quad([point(ring, side), point(ring, side + 1), point(ring + 1, side + 1), point(ring + 1, side)], tint)
                for index in first ..< points.count {
                    normals[index] = simd_normalize((points[index] - centre) / (radius * radius))
                }
            }
        }
    }

    /// Loose leaves round a centre, lit as one soft volume: bushes, hedges, garden plants.
    mutating func leaves(_ centre: SIMD3<Float>, _ radius: SIMD3<Float>, _ foliage: Foliage, _ colour: RGB, rng: inout Rng) {
        let size = foliage.size
        for _ in 0 ..< foliage.count {
            let heading = SIMD3(Float(rng.jitter(2)), Float(rng.next()) * 1.2 - 0.2, Float(rng.jitter(2))) + [0, 0.001, 0]
            let dir = simd_normalize(heading)
            let spot = centre + dir * radius * (0.55 + 0.45 * Float(rng.next()))
            let tilt = simd_normalize(dir + SIMD3(Float(rng.jitter(1)), Float(rng.jitter(1)), Float(rng.jitter(1))))
            let side = simd_normalize(simd_cross(tilt, [0.3, 0.2, 0.9])) * size * (0.6 + 0.8 * Float(rng.next()))
            let ahead = simd_normalize(simd_cross(side, tilt)) * simd_length(side) * 1.5
            let shade = 0.75 + 0.35 * CGFloat(simd_length((spot - centre) / radius))
            let tone = colour.scaled(shade).shifted(rng.jitter(0.1))
            quad(
                [spot - ahead, spot + side * 0.6, spot + ahead, spot - side * 0.6],
                Self.linear(tone),
                normal: simd_normalize(dir * 0.7 + tilt * 0.3)
            )
        }
    }

    func geometry(_ skin: Skin, faded: Bool = false, snow: SnowCover = .settles) -> SCNGeometry {
        func source(_ data: Data, _ semantic: SCNGeometrySource.Semantic, _ parts: Int, _ stride: Int) -> SCNGeometrySource {
            SCNGeometrySource(
                data: data, semantic: semantic, vectorCount: points.count, usesFloatComponents: true, componentsPerVector: parts,
                bytesPerComponent: 4, dataOffset: 0, dataStride: stride
            )
        }
        func data(_ values: [some Any]) -> Data {
            values.withUnsafeBytes { Data($0) }
        }
        let geometry = SCNGeometry(
            sources: [
                source(data(points), .vertex, 3, 16), source(data(normals), .normal, 3, 16),
                source(data(colours), .color, 4, 16), source(data(uvs), .texcoord, 2, 8)
            ],
            elements: [SCNGeometryElement(indices: Array(0 ..< Int32(points.count)), primitiveType: .triangles)]
        )
        geometry.materials = [skin.material(faded: faded, snow: snow)]
        return geometry
    }
}

/// How many leaves make a clump, and how big each is.
struct Foliage {
    var count: Int
    var size: Float
}

/// The shape of a round member.
struct Rod {
    var radius: Float
    var tip: Float?
    var sides = 8
    var cap: RGB?
    var seed: Float = 0
}
