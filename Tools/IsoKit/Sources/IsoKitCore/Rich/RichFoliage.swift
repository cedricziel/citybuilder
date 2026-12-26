// Leaves and stalks where the classic look paints a smooth shape: hedges, bushes, trees, palm fronds, grain.
import AppKit
import SceneKit

extension Builder {
    /// A green cone, ball, box or cylinder as leaves filling its shape, in the shape's own coordinates;
    /// nil for any other geometry.
    func foliage(_ geometry: SCNGeometry, _ colour: RGB) -> SCNGeometry? {
        var mesh = Mesh()
        switch geometry {
        case let ball as SCNSphere:
            var rng = rng(ball.radius, colour.green, 1)
            clump(.zero, SIMD3(repeating: Float(ball.radius)), colour, &rng, &mesh)
        case let cone as SCNCone:
            tiers(height: Float(cone.height), foot: Float(cone.bottomRadius), top: Float(cone.topRadius), colour, &mesh)
        case let tube as SCNCylinder:
            tiers(height: Float(tube.height), foot: Float(tube.radius), top: Float(tube.radius), colour, &mesh)
        case let box as SCNBox:
            leafyBox([Float(box.width), Float(box.height), Float(box.length)] / 2, colour, &mesh)
        default:
            return nil
        }
        return mesh.geometry(.leaf)
    }

    /// Leaves over a dark heart, so the ground never shows through.
    private func clump(_ centre: SIMD3<Float>, _ radius: SIMD3<Float>, _ colour: RGB, _ rng: inout Rng, _ mesh: inout Mesh) {
        mesh.blob(centre, radius * 0.6, colour.scaled(0.45), lumps: 0.2, seed: 11)
        let widest = max(radius.x, radius.z)
        let size = min(0.075, max(0.028, widest * 0.2))
        mesh.leaves(centre, radius, Foliage(count: Int(60 + widest * 260), size: size), colour.scaled(0.8), rng: &rng)
    }

    private func tiers(height: Float, foot: Float, top: Float, _ colour: RGB, _ mesh: inout Mesh) {
        var rng = rng(CGFloat(height), CGFloat(foot), 2)
        let count = max(2, Int(height / max(foot, 0.1) * 1.6))
        for tier in 0 ..< count {
            let at = (Float(tier) + 0.4) / Float(count)
            let radius = max(0.05, foot + (top - foot) * at)
            clump([0, (at - 0.5) * height, 0], [radius, height / Float(count) * 0.8, radius], colour, &rng, &mesh)
        }
    }

    /// Clumps in a row along the box's longer side: a hedge, a trained vine, a frond.
    func leafyBox(_ half: SIMD3<Float>, _ colour: RGB, _ mesh: inout Mesh, at mid: SIMD3<Float> = .zero) {
        var rng = rng(CGFloat(mid.x + half.x), CGFloat(mid.y + half.y), CGFloat(mid.z + half.z))
        let alongX = half.x >= half.z
        let long = alongX ? half.x : half.z, short = alongX ? half.z : half.x
        var reach = -long + short
        repeat {
            let centre = mid + (alongX ? [reach, 0, 0] : [0, 0, reach])
            clump(centre, [short * 1.2, half.y * 1.05, short * 1.2], colour, &rng, &mesh)
            reach += max(short, 0.1) * 1.1
        } while reach <= long - short + 0.01
    }

    /// A field of standing grain filling the block, ears paler than the stalks.
    func stalks(_ lo: SCNVector3, _ hi: SCNVector3, under node: SCNNode) {
        var rng = rng(lo.x, hi.y, lo.z)
        var mesh = Mesh()
        let tone = Finish.wheat.relief.tone, step: Float = 0.065
        for x in stride(from: Float(lo.x), through: Float(hi.x), by: step) {
            for deep in stride(from: Float(lo.z), through: Float(hi.z), by: step) {
                let foot = SIMD3(x + Float(rng.jitter(0.05)), Float(lo.y), deep + Float(rng.jitter(0.05)))
                let high = Float(hi.y - lo.y) * (0.82 + 0.25 * Float(rng.next()))
                let neck = foot + [Float(rng.jitter(0.1)), high * 0.78, Float(rng.jitter(0.1))]
                let tip = neck + [Float(rng.jitter(0.08)), high * 0.22, Float(rng.jitter(0.08))]
                let normal = simd_normalize(SIMD3<Float>(0.4, 0.8, 0.4))
                let side: SIMD3<Float> = [0.012, 0, -0.012]
                mesh.tri([foot - side, foot + side, neck], Mesh.linear(tone.scaled(0.72).varied(&rng, 0.25)), normal: normal)
                mesh.quad(
                    [neck, (neck + tip) / 2 + side * 2.2, tip, (neck + tip) / 2 - side * 2.2],
                    Mesh.linear(tone.scaled(1.12).varied(&rng, 0.25)), normal: normal
                )
            }
        }
        put(mesh, .straw, under: node)
    }
}
