// The ship in the richer look: a curved, planked hull, standing and running rigging and a sail with
// seams and belly. It keeps the classic ship's length, beam, waterline and mast, so nothing moves.
import AppKit
import SceneKit

/// The hull's lines, bow toward +x.
private enum Lines {
    static let end: Float = 2.42, keel: Float = -0.1, waterline: Float = 0.45, deck: Float = 1.0

    /// Half the beam at the gunwale, `x` along the hull.
    static func beam(_ x: Float) -> Float {
        let past = max(0, abs(x) - 1.1) / (end - 1.1)
        return 0.87 * pow(max(0, 1 - past * past), 0.65)
    }

    /// The gunwale rises a little toward bow and stern.
    static func sheer(_ x: Float) -> Float {
        1.02 + 0.2 * pow(abs(x) / end, 4)
    }

    /// A point of the skin: `x` along the gunwale, `level` from the keel (0) to the gunwale (1). The hull
    /// draws in toward the keel, in beam and in length, which rakes the stem and stern.
    static func skin(_ x: Float, _ level: Float, _ side: Float, proud: Float = 0) -> SIMD3<Float> {
        let round = sin(min(1, level * 1.25) * .pi / 2)
        let across = beam(x) * (0.7 + 0.3 * round)
        let height = keel + (sheer(x) - keel) * level
        return [x * (0.82 + 0.18 * level), height, side * (across + (across > 0.01 ? proud : 0))]
    }
}

private let sailcloth = RGB(Palette.sailcloth)
private let rope = RGB(Shore.rope).scaled(0.6)

extension Builder {
    func richHull() {
        var planks = Mesh(), trim = Mesh(), lines = Mesh()
        var rng = rng(2, 7, 28)
        strakes(&planks, &rng)
        fittings(&trim, &rng)
        rigging(&lines)
        put(planks, .wood)
        put(trim, .wood)
        put(lines, .cloth)
    }

    /// Lapped planks: each strake's lower edge stands proud of the one below, tarred under the waterline.
    private func strakes(_ mesh: inout Mesh, _ rng: inout Rng) {
        let levels: [Float] = [0, 0.16, 0.32, 0.48, 0.62, 0.75, 0.87, 1]
        let steps = 26
        for strake in 0 ..< levels.count - 1 {
            let low = levels[strake], high = levels[strake + 1]
            let tarred = strake < 3
            let tone = tarred ? RGB(Shore.tar) : (strake % 2 == 0 ? Tone.board : Tone.board.scaled(0.8))
            for side in [Float(-1), 1] {
                var shade = tone.varied(&rng, 0.14)
                for step in 0 ..< steps {
                    if step % 5 == strake % 5 {
                        shade = tone.varied(&rng, 0.14)
                    }
                    let from = -Lines.end + 2 * Lines.end * Float(step) / Float(steps)
                    let to = from + 2 * Lines.end / Float(steps)
                    let corners = [
                        Lines.skin(from, low, side, proud: 0.03), Lines.skin(to, low, side, proud: 0.03),
                        Lines.skin(to, high, side), Lines.skin(from, high, side)
                    ]
                    var normal = simd_cross(corners[1] - corners[0], corners[3] - corners[0])
                    if normal.z * side < 0 {
                        normal = -normal
                    }
                    mesh.quad(corners, Mesh.linear(shade), normal: simd_normalize(normal + [0, 0, side * 0.001]))
                    // The deck, plank by plank from side to middle.
                    if strake == 0 {
                        deck(&mesh, from, to, side, shade: Tone.pale.scaled(step % 2 == 0 ? 0.78 : 0.68))
                    }
                }
            }
        }
    }

    private func deck(_ mesh: inout Mesh, _ from: Float, _ to: Float, _ side: Float, shade: RGB) {
        let near = Lines.deck - 0.02
        mesh.quad(
            [
                [from, near, 0], [to, near, 0],
                [to, near, side * Lines.beam(to) * 0.98], [from, near, side * Lines.beam(from) * 0.98]
            ],
            Mesh.linear(shade), normal: [0, 1, 0]
        )
    }

    /// Wale, gunwale, stem, sternpost, rudder, the aft castle and a few things on deck.
    private func fittings(_ mesh: inout Mesh, _ rng: inout Rng) {
        let steps = 22
        for side in [Float(-1), 1] {
            for step in 0 ..< steps {
                let from = -Lines.end + 2 * Lines.end * Float(step) / Float(steps)
                let to = from + 2 * Lines.end / Float(steps)
                mesh.rod(Lines.skin(from, 1, side), Lines.skin(to, 1, side), Rod(radius: 0.055, sides: 6), Tone.beam)
                mesh.rod(
                    Lines.skin(from, 0.48, side, proud: 0.03), Lines.skin(to, 0.48, side, proud: 0.03),
                    Rod(radius: 0.04, sides: 5), Tone.beam
                )
            }
        }
        for end in [Float(-1), 1] {
            let tip = end * Lines.end
            mesh.rod(
                Lines.skin(tip, 0, 1), Lines.skin(tip, 1, 1) + [0, end > 0 ? 0.3 : 0.12, 0],
                Rod(radius: 0.07, sides: 6), Tone.beam
            )
        }
        mesh.box([-2.34, 0.05, -0.04], [-2.14, 0.85, 0.04], bevel: 0.015, Tone.beam)
        castle(&mesh, &rng)
        mesh.box([0.75, Lines.deck - 0.02, -0.42], [1.15, Lines.deck + 0.25, 0.02], bevel: 0.03, Tone.board.scaled(1.1))
        for (x, deep) in [(Float(1.35), Float(0.2)), (1.15, 0.38)] {
            mesh.rod([x, Lines.deck - 0.02, deep], [x, Lines.deck + 0.3, deep], Rod(radius: 0.14, sides: 10, cap: Tone.pale), Tone.board)
        }
    }

    private func castle(_ mesh: inout Mesh, _ rng: inout Rng) {
        let fore: Float = -1.0, aft: Float = -1.95, top: Float = 1.52
        for step in 0 ..< 9 {
            let near = -0.72 + Float(step) * 0.16
            mesh.box([fore - 0.07, Lines.deck - 0.02, near + 0.004], [fore, top, near + 0.156], bevel: 0.012, Tone.board.varied(&rng, 0.2))
        }
        for side in [Float(-1), 1] {
            let outer = side * Lines.beam(fore), inner = side * Lines.beam(aft)
            for level in [Float(1.12), 1.29, 1.46] {
                mesh.rod(
                    [fore, level, outer * 0.96],
                    [aft, level, inner * 0.96],
                    Rod(radius: 0.072, sides: 5),
                    Tone.board.varied(&rng, 0.2)
                )
            }
            for x in [fore, (fore + aft) / 2, aft] {
                let rail = side * Lines.beam(x) * 0.96
                mesh.rod([x, Lines.deck, rail], [x, top + 0.14, rail], Rod(radius: 0.045, sides: 6), Tone.beam)
            }
            mesh.rod([fore, top + 0.1, outer * 0.96], [aft, top + 0.1, inner * 0.96], Rod(radius: 0.035, sides: 5), Tone.beam)
        }
        let back = Lines.beam(aft) * 0.96
        for level in [Float(1.12), 1.29, 1.46] {
            mesh.rod([aft, level, -back], [aft, level, back], Rod(radius: 0.072, sides: 5), Tone.board)
        }
        mesh.quad(
            [[fore, top, -0.76], [fore, top, 0.76], [aft, top, back], [aft, top, -back]],
            Mesh.linear(Tone.pale.scaled(0.7)), normal: [0, 1, 0]
        )
    }

    /// Mast, yard, stays, shrouds and braces.
    private func rigging(_ mesh: inout Mesh) {
        let mast: Float = 0.2, head: Float = 4.3
        mesh.rod([mast, Lines.deck - 0.05, 0], [mast, head, 0], Rod(radius: 0.1, tip: 0.065, sides: 9, cap: Tone.pale), Tone.board)
        mesh.rod([0.3, 4.0, -1.2], [0.3, 4.0, 1.2], Rod(radius: 0.055, sides: 7, cap: Tone.pale), Tone.beam)
        for level in [Float(1.6), 2.6, 4.1] {
            mesh.rod([mast, level - 0.04, 0], [mast, level + 0.04, 0], Rod(radius: 0.12, sides: 9), Tone.iron)
        }
        let line = Rod(radius: 0.02, sides: 4)
        let top: SIMD3<Float> = [mast, head - 0.08, 0]
        mesh.rod(top, [Lines.end - 0.05, Lines.sheer(Lines.end) + 0.22, 0], line, rope)
        mesh.rod(top, [-1.95, 1.62, 0], line, rope)
        for side in [Float(-1), 1] {
            for x in [Float(-0.55), -0.2] {
                mesh.rod(top, Lines.skin(x, 1, side), line, rope)
            }
            mesh.rod([0.3, 4.0, side * 1.18], [-1.5, 1.6, side * 0.72], line, rope)
        }
        // Ratlines between each pair of shrouds.
        for side in [Float(-1), 1] {
            let first = Lines.skin(-0.55, 1, side), second = Lines.skin(-0.2, 1, side)
            for rung in 1 ..< 7 {
                let up = Float(rung) / 8
                mesh.rod(first + (top - first) * up, second + (top - second) * up, Rod(radius: 0.012, sides: 3), rope)
            }
        }
    }

    /// The square sail: cloths sewn edge to edge, a reef band, and a belly that slackens in frame 1.
    func richSail(luff: Int) {
        var rng = rng(3, 5, 30)
        var mesh = Mesh()
        let slack: Float = luff == 0 ? 0 : 1
        let width = 2.2 - 0.15 * slack, height: Float = 2.1
        let columns = 24, rows = 10, cloths = 6
        let lean = tan(0.08 + 0.1 * slack), level: Float = 2.85, mid = 0.42 - 0.12 * slack
        func point(_ column: Int, _ row: Int) -> SIMD3<Float> {
            let across = Float(column) / Float(columns), up = Float(row) / Float(rows)
            // Full in the middle, held at the yard, freer at the foot.
            let full = sin(across * .pi) * sin((0.18 + 0.82 * up) * .pi)
            let ripple = slack * 0.07 * sin(across * .pi * 4) * (1 - up)
            let belly = (0.3 - 0.17 * slack) * full + ripple
            let y = level - height / 2 + up * height + 0.1 * sin(across * .pi) * max(0, 1 - up * 3)
            return [mid - (y - level) * lean + belly - 0.08, y, (across - 0.5) * width]
        }
        var tones: [RGB] = []
        for index in 0 ..< cloths {
            tones.append(sailcloth.scaled(index % 2 == 0 ? 1.0 : 0.9).varied(&rng, 0.05))
        }
        for column in 0 ..< columns {
            for row in 0 ..< rows {
                let corners = [point(column, row), point(column + 1, row), point(column + 1, row + 1), point(column, row + 1)]
                var normal = simd_cross(corners[1] - corners[0], corners[3] - corners[0])
                if normal.x < 0 {
                    normal = -normal
                }
                let tone = row == 6 ? tones[column * cloths / columns].scaled(0.8) : tones[column * cloths / columns]
                mesh.quad(corners, Mesh.linear(tone), normal: simd_normalize(normal))
            }
        }
        let seam = Rod(radius: 0.012, sides: 3)
        for column in stride(from: 0, through: columns, by: columns / cloths) {
            let edge = column == 0 || column == columns
            for row in 0 ..< rows {
                mesh.rod(
                    point(column, row) + [0.012, 0, 0], point(column, row + 1) + [0.012, 0, 0],
                    edge ? Rod(radius: 0.028, sides: 4) : seam, edge ? rope : sailcloth.scaled(0.6)
                )
            }
        }
        for column in 0 ..< columns {
            mesh.rod(point(column, 0), point(column + 1, 0), Rod(radius: 0.028, sides: 4), rope)
        }
        for column in stride(from: 2, to: columns, by: 4) {
            let tie = point(column, 6) + [0.03, 0, 0]
            mesh.rod(tie, tie - [0, 0.14, 0], seam, rope)
        }
        put(mesh, .cloth)
    }
}
