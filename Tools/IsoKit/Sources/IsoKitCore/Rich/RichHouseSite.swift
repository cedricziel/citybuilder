// Where dressing fits on a built house: its walls, doors and window panes, and the ground already taken.
import AppKit
import SceneKit

/// A window pane, as a rectangle on a south or east face.
struct Pane {
    let south: Bool
    /// The pane's z on a south face, its x on an east one.
    let plane: CGFloat
    let along: ClosedRange<CGFloat>
    let height: ClosedRange<CGFloat>
}

struct Doorway {
    let south: Bool
    let along: CGFloat
    let width: CGFloat
    let top: CGFloat
}

struct HouseSite {
    /// The ground storey's two seen faces.
    let southZ: CGFloat, eastX: CGFloat
    let acrossX: ClosedRange<CGFloat>, deepZ: ClosedRange<CGFloat>
    let wallTop: CGFloat
    let panes: [Pane]
    let doors: [Doorway]
    private var taken: Set<Int> = []

    /// The direction from the scene towards the camera.
    static let toViewer: SCNVector3 = {
        let way = Iso.forward
        return SCNVector3(-way.x, -way.y, -way.z).normalized
    }()

    private static let cell: CGFloat = 0.2

    init?(_ kit: Builder) {
        let ground = kit.masses.filter { $0.lo.y < 1.1 && $0.hi.x - $0.lo.x > 2 && $0.hi.z - $0.lo.z > 2 }
        func size(_ mass: Mass) -> CGFloat {
            (mass.hi.x - mass.lo.x) * (mass.hi.z - mass.lo.z) * (mass.hi.y - mass.lo.y)
        }
        guard let main = ground.max(by: { size($0) < size($1) }) else { return nil }
        southZ = main.hi.z
        eastX = main.hi.x
        acrossX = main.lo.x ... main.hi.x
        deepZ = main.lo.z ... main.hi.z
        wallTop = main.hi.y
        doors = kit.doorways
        panes = Self.panes(of: kit.root)
        for point in CellFit.corners(of: kit.root, exact: true) where point.y > 0.28 && point.y < 2 {
            taken.insert(Self.key(point.x, point.z))
        }
        for mass in kit.masses where mass.lo.y < 1.5 {
            for across in stride(from: mass.lo.x, through: mass.hi.x, by: Self.cell) {
                for deep in stride(from: mass.lo.z, through: mass.hi.z, by: Self.cell) {
                    taken.insert(Self.key(across, deep))
                }
            }
        }
    }

    private static func key(_ across: CGFloat, _ deep: CGFloat) -> Int {
        Int((across / cell).rounded(.down)) * 1000 + Int((deep / cell).rounded(.down))
    }

    static func panes(of root: SCNNode) -> [Pane] {
        var panes: [Pane] = []
        root.enumerateHierarchy { node, _ in
            guard let geometry = node.geometry, geometry.materials.contains(where: Finish.isPane) else { return }
            let (lo, hi) = geometry.boundingBox
            let corners = [lo.x, hi.x].flatMap { across in
                [lo.y, hi.y].flatMap { up in
                    [lo.z, hi.z].map { node.convertPosition(SCNVector3(across, up, $0), to: nil) }
                }
            }
            let xs = corners.map(\.x), ys = corners.map(\.y), zs = corners.map(\.z)
            guard let left = xs.min(), let right = xs.max(), let low = ys.min(), let high = ys.max(), let back = zs.min(),
                  let front = zs.max()
            else { return }
            let south = front - back < right - left
            panes.append(Pane(
                south: south, plane: south ? front : right, along: south ? left ... right : back ... front, height: low ... high
            ))
        }
        return panes
    }

    /// True when a triangle of `corners` (three per triangle) stands between the camera and `pane`.
    static func covers(_ corners: [SCNVector3], _ pane: Pane) -> Bool {
        let way = toViewer
        let samples = [0.08, 0.36, 0.64, 0.92] as [CGFloat]
        let targets = samples.flatMap { across in
            samples.map { up in
                let along = pane.along.lowerBound + across * (pane.along.upperBound - pane.along.lowerBound)
                let level = pane.height.lowerBound + up * (pane.height.upperBound - pane.height.lowerBound)
                return pane.south ? SCNVector3(along, level, pane.plane) : SCNVector3(pane.plane, level, along)
            }
        }
        return stride(from: 0, to: corners.count - corners.count % 3, by: 3).contains { first in
            let base = corners[first], one = corners[first + 1] - base, two = corners[first + 2] - base
            let normal = way.cross(two), det = one.dot(normal)
            guard abs(det) > 1e-9 else { return false }
            return targets.contains { target in
                let from = target - base
                let across = from.dot(normal) / det
                guard across >= 0, across <= 1 else { return false }
                let turned = from.cross(one)
                let along = way.dot(turned) / det
                return along >= 0 && across + along <= 1 && two.dot(turned) / det > 0.02
            }
        }
    }

    func hidesAPane(_ prop: SCNNode) -> Bool {
        let corners = CellFit.corners(of: prop, exact: true)
        return panes.contains { Self.covers(corners, $0) }
    }

    /// True when `prop` stands between the camera and a doorway above its step.
    func hidesADoor(_ prop: SCNNode) -> Bool {
        let corners = CellFit.corners(of: prop, exact: true)
        return doors.contains { door in
            let half = door.width * 0.4
            let opening = Pane(
                south: door.south, plane: door.south ? southZ : eastX, along: door.along - half ... door.along + half,
                height: 0.6 ... max(door.top - 0.2, 0.6)
            )
            return Self.covers(corners, opening)
        }
    }

    /// True when a doorway lies within `width` of `along`.
    func meetsADoor(south: Bool, along: CGFloat, width: CGFloat) -> Bool {
        doors.contains { $0.south == south && abs($0.along - along) < ($0.width + width) / 2 }
    }

    /// True when `prop` stands on free ground inside the plot.
    func isFree(_ prop: SCNNode) -> Bool {
        CellFit.corners(of: prop, exact: true).allSatisfy { point in
            point.x > 0.15 && point.x < 7.85 && point.z > 0.15 && point.z < 7.85
                && (point.y <= 0.1 || !taken.contains(Self.key(point.x, point.z)))
        }
    }

    /// Free ground, and no door hidden behind.
    func isClear(_ prop: SCNNode) -> Bool {
        isFree(prop) && !hidesADoor(prop)
    }

    mutating func take(_ prop: SCNNode) {
        for point in CellFit.corners(of: prop, exact: true) where point.y > 0.1 {
            taken.insert(Self.key(point.x, point.z))
        }
    }
}
