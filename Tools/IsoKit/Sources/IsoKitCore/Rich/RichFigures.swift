// People and animals in the richer look: rounded, tapered limbs, cloth that falls in folds, boots and hide. Every part is fixed to the body
// it belongs to and none takes world-space grain, so a
// walk cycle moves shapes and never makes their surface crawl. A sheep keeps its smooth body:
// at this size locks of fleece read as speckle.
import AppKit
import SceneKit

/// One ring of a turned shape: how high, how wide, and how deep its folds are there.
struct Ring {
    var height: Float
    var radius: Float
    var fold: Float = 0
}

extension Builder {
    /// A rounded member, thicker where it starts.
    func richLimb(_ from: SCNVector3, _ to: SCNVector3, radius: CGFloat, _ colour: NSColor) {
        let tone = RGB(colour), start = from.simd, end = to.simd, wide = Float(radius) * 1.1, narrow = wide * 0.78
        var mesh = Mesh()
        mesh.rod(start, end, Rod(radius: wide, tip: narrow, sides: 10), tone)
        mesh.blob(start, SIMD3(repeating: wide), tone, lumps: 0, seed: 1)
        mesh.blob(end, SIMD3(repeating: narrow), tone, lumps: 0, seed: 2)
        put(mesh, .figure)
    }

    /// A shape turned about the upright axis through `centre`, pleated into `folds`: the ridges catch the
    /// light and the valleys are dyed a shade darker.
    @discardableResult
    func turnedCloth(_ rings: [Ring], folds: Int, at centre: SCNVector3, _ colour: NSColor) -> SCNNode? {
        let tone = RGB(colour), sides = folds * 4
        var mesh = Mesh()
        func point(_ ring: Ring, _ side: Int) -> SIMD3<Float> {
            let angle = Float(side) / Float(sides) * 2 * .pi
            let reach = ring.radius * (1 + ring.fold * cos(angle * Float(folds)))
            return [cos(angle) * reach, ring.height, sin(angle) * reach]
        }
        for index in 1 ..< rings.count {
            let low = rings[index - 1], high = rings[index]
            for side in 0 ..< sides {
                let pleat = cos((Float(side) + 0.5) / Float(sides) * 2 * .pi * Float(folds))
                let shade = tone.scaled(1 + CGFloat(pleat * max(low.fold, high.fold)) * 0.9)
                let corners = [point(low, side), point(high, side), point(high, side + 1), point(low, side + 1)]
                mesh.quad(corners, Mesh.linear(shade))
            }
        }
        for (ring, up) in [(rings[0], Float(-1)), (rings[rings.count - 1], 1)] {
            for side in 0 ..< sides {
                let cap: SIMD3<Float> = [0, ring.height, 0]
                mesh.tri([cap, point(ring, side), point(ring, side + 1)], Mesh.linear(tone.scaled(0.8)), normal: [0, up, 0])
            }
        }
        let node = put(mesh, .figure)
        node?.position = centre
        return node
    }

    /// A tunic: a flared hem under a belt, then chest, rounded shoulders and the neck.
    func tunic(_ width: CGFloat, at centre: SCNVector3, _ colour: NSColor) {
        let wide = Float(width)
        let rings = [
            Ring(height: -0.36, radius: 0.235 * wide, fold: 0.09), Ring(height: -0.16, radius: 0.17 * wide, fold: 0.02),
            Ring(height: 0.08, radius: 0.2 * wide), Ring(height: 0.24, radius: 0.215 * wide),
            Ring(height: 0.31, radius: 0.17 * wide), Ring(height: 0.35, radius: 0.07 * wide)
        ]
        turnedCloth(rings, folds: 6, at: centre, colour)?.scale = SCNVector3(0.75, 1, 1)
        let belt = [Ring(height: -0.19, radius: 0.182 * wide), Ring(height: -0.12, radius: 0.182 * wide)]
        turnedCloth(belt, folds: 6, at: centre, Cloth.leather)?.scale = SCNVector3(0.75, 1, 1)
    }

    /// A long skirt in deep folds.
    func pleatedSkirt(at centre: SCNVector3, _ colour: NSColor) {
        let rings = [
            Ring(height: -0.43, radius: 0.305, fold: 0.06), Ring(height: -0.12, radius: 0.245, fold: 0.04),
            Ring(height: 0.24, radius: 0.18, fold: 0.03), Ring(height: 0.43, radius: 0.16)
        ]
        turnedCloth(rings, folds: 7, at: centre, colour)?.scale = SCNVector3(0.85, 1, 1)
    }

    /// A leather boot: heel, a rounded toe, and a darker sole.
    func boot(at ankle: SCNVector3) {
        var mesh = Mesh()
        let at = ankle.simd, leather = RGB(Cloth.leather)
        mesh.rod(at + [-0.02, -0.01, 0], at + [0.11, -0.025, 0], Rod(radius: 0.07, tip: 0.055, sides: 10), leather.scaled(1.25))
        mesh.blob(at + [-0.02, -0.01, 0], [0.07, 0.07, 0.07], leather.scaled(1.25), lumps: 0, seed: 1)
        mesh.blob(at + [0.11, -0.025, 0], [0.055, 0.055, 0.06], leather.scaled(1.25), lumps: 0, seed: 2)
        mesh.box(at + [-0.08, -0.07, -0.06], at + [0.16, -0.045, 0.06], bevel: 0.01, leather.scaled(0.6))
        put(mesh, .figure)
    }

    /// A neck that is thick at the shoulder and narrows to the head.
    func neck(_ from: SCNVector3, _ to: SCNVector3, girth: CGFloat, _ colour: NSColor) {
        var mesh = Mesh()
        let wide = Float(girth) * 0.52, tone = RGB(colour)
        mesh.rod(from.simd, to.simd, Rod(radius: wide, tip: wide * 0.55, sides: 12), tone)
        mesh.blob(from.simd, SIMD3(repeating: wide), tone, lumps: 0, seed: 1)
        put(mesh, .figure)
    }

    /// A plank crate with darker battens round its ends.
    func crateLoad(_ lo: SCNVector3, _ hi: SCNVector3) {
        var mesh = Mesh()
        let low = lo.simd, high = hi.simd, tone = RGB(Cloth.deal)
        mesh.box(low, high, bevel: 0.025, tone)
        for x in [low.x, high.x - 0.07] {
            mesh.box(
                [x, low.y - 0.012, low.z - 0.012],
                [x + 0.07, high.y + 0.012, high.z + 0.012],
                bevel: 0.012,
                tone.scaled(0.68)
            )
        }
        put(mesh, .figure)
    }

    /// A cow's barrel with shoulders, rump, a hanging belly, its patches and an udder.
    func hide(at centre: SCNVector3, _ half: SIMD3<Float>, _ coat: NSColor, patch: NSColor) {
        let tone = RGB(coat), pale = RGB(patch), middle = centre.simd
        var mesh = Mesh()
        func lump(_ offset: SIMD3<Float>, _ size: SIMD3<Float>, _ colour: RGB) {
            mesh.blob(middle + offset * half, size * half, colour, lumps: 0, seed: 3)
        }
        lump([0, 0, 0], [0.95, 0.95, 0.95], tone)
        lump([0.5, 0.12, 0], [0.45, 1.0, 0.98], tone)
        lump([-0.55, 0.14, 0], [0.45, 0.98, 1.02], tone)
        lump([-0.05, -0.22, 0], [0.62, 0.9, 1.04], tone.scaled(0.94))
        lump([-0.2, 0.3, 0.12], [0.34, 0.74, 0.93], pale)
        lump([0.38, -0.05, -0.14], [0.22, 0.72, 0.92], pale)
        lump([-0.48, -0.9, 0], [0.17, 0.34, 0.45], RGB(0.72, 0.52, 0.46))
        put(mesh, .figure)
    }

    /// Ears and a muzzle on a grazer's head, `size` its girth.
    func face(at head: SCNVector3, size: CGFloat, ears: NSColor, muzzle: NSColor, nod: CGFloat) {
        var mesh = Mesh()
        let at = head.simd, girth = Float(size), tilt = Float(nod)
        let ahead: SIMD3<Float> = [cos(tilt), sin(tilt), 0]
        mesh.blob(at + ahead * girth * 0.48, [girth * 0.2, girth * 0.2, girth * 0.24], RGB(muzzle), lumps: 0, seed: 1)
        for side in [Float(-1), 1] {
            let root = at + [-girth * 0.12, girth * 0.18, side * girth * 0.28]
            mesh.rod(
                root, root + [-girth * 0.06, girth * 0.02, side * girth * 0.38],
                Rod(radius: girth * 0.11, tip: girth * 0.03, sides: 6), RGB(ears)
            )
        }
        put(mesh, .figure)
    }

    /// A hen's folded wings, beak and fanned tail.
    func plumage(head: SCNVector3) {
        var mesh = Mesh()
        let tone = RGB(Hide.hen), beak = head.simd
        for side in [Float(-1), 1] {
            mesh.blob([-0.02, 0.21, side * 0.1], [0.1, 0.07, 0.035], tone.scaled(0.72), lumps: 0.1, seed: 4)
        }
        for (index, lean) in [Float(-0.05), 0, 0.05].enumerated() {
            mesh.rod(
                [-0.12, 0.24, lean * 0.6],
                [-0.24, 0.37 - abs(lean), lean],
                Rod(radius: 0.035, tip: 0.008, sides: 5),
                tone.scaled(index == 1 ? 0.55 : 0.75)
            )
        }
        mesh.rod(
            beak + [0.045, -0.005, 0],
            beak + [0.11, -0.025, 0],
            Rod(radius: 0.022, tip: 0.003, sides: 5),
            RGB(0.82, 0.62, 0.2)
        )
        put(mesh, .figure)
    }
}
