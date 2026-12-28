// isokit: the rooks over a town and the gulls by its coast, small models in the shared light rig. Each kind
// renders 8 screen headings x 4 wing-beat frames as `bird-<kind>-<heading>-<frame>`, with no baked shadow:
// the game lays a soft one on the ground far below.
import AppKit
import SceneKit

struct Plumage {
    let name: String
    let halfSpan: CGFloat
    let body, wing, tip, head, beak: NSColor
    let beakRadius: CGFloat

    private static func rgb(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat) -> NSColor {
        NSColor(red: red, green: green, blue: blue, alpha: 1)
    }

    /// Albedos tuned in the rich light to the approved colours: a grey-brown rook, a warm white gull.
    static let all = [
        Plumage(
            name: "rook", halfSpan: 0.66, body: rgb(0.07, 0.08, 0.11), wing: rgb(0.09, 0.11, 0.15), tip: rgb(0.04, 0.04, 0.06),
            head: rgb(0.05, 0.06, 0.09), beak: rgb(0.32, 0.31, 0.26), beakRadius: 0.035
        ),
        Plumage(
            name: "gull", halfSpan: 0.76, body: rgb(0.70, 0.75, 0.74), wing: rgb(0.45, 0.55, 0.67), tip: rgb(0.07, 0.10, 0.20),
            head: rgb(0.73, 0.78, 0.74), beak: rgb(0.86, 0.48, 0.05), beakRadius: 0.028
        )
    ]
}

private struct WingPose {
    let inner, outer, reach: CGFloat
}

/// Wing angles above level and how much of the span shows: up, the wide mid-beat, down, recovery.
private let wingBeat = [
    WingPose(inner: 38, outer: 58, reach: 0.92), WingPose(inner: 8, outer: 2, reach: 1.0),
    WingPose(inner: -26, outer: -48, reach: 0.92), WingPose(inner: 14, outer: -20, reach: 0.8)
]

/// The screen directions, counter-clockwise from east, a bird is rendered in.
private let birdHeadings = ["e", "ne", "n", "nw", "w", "sw", "s", "se"]

extension Recipes {
    static let birdCell = SpriteCell(footprint: 1, heightPx: 32, widthPx: 32)

    static let birds: [Recipe] = Plumage.all.flatMap { plumage in
        birdHeadings.enumerated().map { turn, heading in
            let angle = CGFloat(turn) * .pi / 4
            // Screen right is world (1, 0, -1); away up the screen is (-1, 0, -1), seen half as long.
            let yaw = atan2(cos(angle) + 2 * sin(angle), cos(angle) - 2 * sin(angle))
            return Recipe(
                id: "bird-\(plumage.name)-\(heading)", entry: "bird", cell: birdCell, constructionFrames: 0,
                operationalFrames: wingBeat.count,
                moving: MovingPart(name: "wings") { kit, frame in kit.bird(plumage, frame: frame, yaw: yaw) },
                customStages: true, plot: nil, unit: true
            ) { _, _ in }
        }
    }
}

private extension Builder {
    /// The whole bird at wing-beat `frame`, turned by `yaw` from +x, in the middle of the cell.
    func bird(_ plumage: Plumage, frame: Int, yaw: CGFloat) {
        let local = Builder(look: look)
        local.walks = look == .rich
        local.ball(SCNVector3(0, 0, 0), radius: 0.115, plumage.body, scale: SCNVector3(2.5, 1, 1.05))
        local.ball(SCNVector3(0.3, 0.04, 0), radius: 0.09, plumage.head, scale: SCNVector3(1.15, 1, 1))
        local.limb(SCNVector3(0.37, 0.035, 0), SCNVector3(0.5, 0.01, 0), radius: plumage.beakRadius, plumage.beak)
        let tail = [SCNVector3(-0.2, 0, -0.05), SCNVector3(-0.55, 0.02, -0.14), SCNVector3(-0.58, 0.02, 0.14), SCNVector3(-0.2, 0, 0.05)]
        local.root.addChildNode(wingPlate(tail, plumage.name == "rook" ? plumage.tip : plumage.body))
        for side: CGFloat in [-1, 1] {
            local.root.addChildNode(wing(plumage, side: side, pose: wingBeat[frame]))
        }
        local.root.position = Recipes.birdCell.anchor + Iso.up * (CGFloat(Recipes.birdCell.heightPx) / 2 / Iso.pxPerMetre)
        local.root.eulerAngles = SCNVector3(0, yaw, 0)
        local.root.enumerateHierarchy { node, _ in node.castsShadow = false }
        root.addChildNode(local.root)
    }

    /// An arm and a hand that sweeps back to a dark tip.
    func wing(_ plumage: Plumage, side: CGFloat, pose: WingPose) -> SCNNode {
        let elbow = plumage.halfSpan * 0.5 * pose.reach, hand = plumage.halfSpan * 0.6 * pose.reach
        let shoulder = SCNNode()
        shoulder.position = SCNVector3(0.02, 0.03, side * 0.08)
        shoulder.eulerAngles.x = -side * pose.inner * .pi / 180
        let arm = [SCNVector3(0.17, 0, 0), SCNVector3(0.16, 0, side * elbow), SCNVector3(-0.14, 0, side * elbow), SCNVector3(-0.19, 0, 0)]
        shoulder.addChildNode(wingPlate(arm, plumage.wing))
        let wrist = SCNNode()
        wrist.position = SCNVector3(0, 0, side * elbow)
        wrist.eulerAngles.x = -side * (pose.outer - pose.inner) * .pi / 180
        let split: CGFloat = 0.62
        func lead(_ along: CGFloat) -> SCNVector3 {
            SCNVector3(0.16 - 0.3 * along * along, 0, side * hand * along)
        }
        func trail(_ along: CGFloat) -> SCNVector3 {
            SCNVector3(-0.14 - 0.1 * along, 0, side * hand * along)
        }
        wrist.addChildNode(wingPlate([lead(0), lead(split), trail(split), trail(0)], plumage.wing))
        wrist.addChildNode(wingPlate([lead(split), lead(1), trail(1), trail(split)], plumage.tip))
        shoulder.addChildNode(wrist)
        return shoulder
    }

    /// A thin flat plate with the convex outline `points` in the x-z plane.
    func wingPlate(_ points: [SCNVector3], _ colour: NSColor) -> SCNNode {
        let half = SCNVector3(0, 0.014, 0)
        let top = points.map { $0 + half }, bottom = points.map { $0 - half }
        var vertices: [SCNVector3] = [], normals: [SCNVector3] = []
        func triangle(_ first: SCNVector3, _ second: SCNVector3, _ third: SCNVector3, facing outward: SCNVector3) {
            var normal = (second - first).cross(third - first).normalized
            var corners = [first, second, third]
            if normal.dot(outward) < 0 {
                normal = SCNVector3(0, 0, 0) - normal
                corners = [first, third, second]
            }
            vertices += corners
            normals += [normal, normal, normal]
        }
        for index in 1 ..< points.count - 1 {
            triangle(top[0], top[index], top[index + 1], facing: SCNVector3(0, 1, 0))
            triangle(bottom[0], bottom[index], bottom[index + 1], facing: SCNVector3(0, -1, 0))
        }
        let centre = points.reduce(SCNVector3(0, 0, 0), +) * (1 / CGFloat(points.count))
        for index in points.indices {
            let next = (index + 1) % points.count, out = (points[index] + points[next]) * 0.5 - centre
            triangle(top[index], top[next], bottom[next], facing: out)
            triangle(top[index], bottom[next], bottom[index], facing: out)
        }
        let geometry = SCNGeometry(
            sources: [SCNGeometrySource(vertices: vertices), SCNGeometrySource(normals: normals)],
            elements: [SCNGeometryElement(indices: (0 ..< Int32(vertices.count)).map(\.self), primitiveType: .triangles)]
        )
        let material = Finish.paint(colour).material()
        material.isDoubleSided = true
        geometry.materials = [material]
        return SCNNode(geometry: geometry)
    }
}
