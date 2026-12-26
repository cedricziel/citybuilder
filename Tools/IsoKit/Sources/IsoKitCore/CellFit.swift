import Foundation
import SceneKit

/// Where world points land in a sprite cell, in @1x points measured from the cell's bottom-centre
/// anchor (x to the right, y up). Pure maths, so it runs without a GPU.
public enum Projection {
    static let right = SCNVector3(Iso.invRoot2, 0, -Iso.invRoot2)

    public static func screen(_ point: SCNVector3, in cell: SpriteCell) -> CGPoint {
        let rel = point - cell.anchor
        return CGPoint(
            x: CGFloat(cell.widthPx) / 2 + rel.dot(right) * Iso.pxPerMetre,
            y: rel.dot(Iso.up) * Iso.pxPerMetre
        )
    }
}

/// Checks that nothing a recipe builds is clipped by its cell.
public enum CellFit {
    struct Bounds {
        var min: SCNVector3
        var max: SCNVector3
    }

    /// World-space corners of every geometry under `root`, or with `castersOnly` of those that cast a
    /// shadow (a self-lit flame casts none). With `exact`, a built mesh gives its own vertices: a unit
    /// has no margin for the empty corners of a box round a stay or a curved hull.
    static func corners(of root: SCNNode, castersOnly: Bool = false, exact: Bool = false) -> [SCNVector3] {
        var points: [SCNVector3] = []
        root.enumerateHierarchy { node, _ in
            guard let geometry = node.geometry, !castersOnly || node.castsShadow else { return }
            if exact, type(of: geometry) == SCNGeometry.self {
                points += vertices(of: geometry).map { node.convertPosition($0, to: nil) }
                return
            }
            let (lo, hi) = geometry.boundingBox
            for x in [lo.x, hi.x] {
                for y in [lo.y, hi.y] {
                    for depth in [lo.z, hi.z] {
                        points.append(node.convertPosition(SCNVector3(x, y, depth), to: nil))
                    }
                }
            }
        }
        return points
    }

    private static func vertices(of geometry: SCNGeometry) -> [SCNVector3] {
        guard let source = geometry.sources(for: .vertex).first else { return [] }
        return source.data.withUnsafeBytes { bytes in
            (0 ..< source.vectorCount).map { index in
                let at = source.dataOffset + index * source.dataStride
                let value = { (part: Int) in CGFloat(bytes.loadUnaligned(fromByteOffset: at + part * 4, as: Float.self)) }
                return SCNVector3(value(0), value(1), value(2))
            }
        }
    }

    static func worldBounds(of root: SCNNode) -> Bounds {
        let points = corners(of: root)
        guard let first = points.first else { return Bounds(min: SCNVector3(0, 0, 0), max: SCNVector3(0, 0, 0)) }
        return points.reduce(Bounds(min: first, max: first)) { bounds, point in
            Bounds(
                min: SCNVector3(min(bounds.min.x, point.x), min(bounds.min.y, point.y), min(bounds.min.z, point.z)),
                max: SCNVector3(max(bounds.max.x, point.x), max(bounds.max.y, point.y), max(bounds.max.z, point.z))
            )
        }
    }

    /// The plot slab overhangs the footprint by 12 cm (about 1 pt) on purpose, to be cropped. A unit
    /// has no plot, so nothing of it may cross the cell's edge.
    static func edgeTolerance(for recipe: Recipe) -> CGFloat {
        recipe.unit ? 0 : 1.5
    }

    /// What each check covers: every construction stage, or for a unit every frame with its moving part.
    static func fitBuilds(of recipe: Recipe, look: Look = .shipped) -> [(label: String, root: SCNNode)] {
        guard recipe.unit else { return recipe.allStages.map { ("\($0)", recipe.build(stage: $0, look: look)) } }
        return (0 ..< recipe.operationalFrames).map { ("frame \($0)", recipe.unitModel($0, look: look)) }
    }

    /// Where the sun casts `point` onto the ground.
    static func shadow(of point: SCNVector3) -> SCNVector3 {
        let sun = Rig.sunOffset
        return point - sun * (point.y / sun.y)
    }

    /// A unit has no plot to hide its edges: its feet and its baked shadow (with a point of penumbra) must
    /// stay inside the cell on the left, the right and the bottom, or the sprite shows a hard cut.
    static let unitShadowMargin: CGFloat = 0.5

    static func unitProblems(_ recipe: Recipe, _ stage: String, _ corners: [SCNVector3], casters: [SCNVector3]) -> [String] {
        let body = corners.map { Projection.screen($0, in: recipe.cell) }
        let shade = casters.filter { $0.y > 0.01 }.map { Projection.screen(shadow(of: $0), in: recipe.cell) }
        var problems: [String] = []
        if let bottom = body.map(\.y).min(), bottom < 0 {
            problems.append("\(recipe.id) \(stage): bottom at \(String(format: "%.1f", bottom)) pt is below the cell")
        }
        let margin = unitShadowMargin, width = CGFloat(recipe.cell.widthPx)
        let left = shade.map(\.x).min() ?? margin, right = shade.map(\.x).max() ?? margin
        let low = shade.map(\.y).min() ?? margin
        if left < margin || right > width - margin || low < margin {
            problems.append(String(
                format: "%@ %@: shadow reaches %.1f…%.1f pt across and %.1f pt up, outside %d pt with a %.0f pt margin",
                recipe.id, stage, left, right, low, recipe.cell.widthPx, margin
            ))
        }
        return problems
    }

    /// A building's baked shadow falls across its plot and past it; it may not leave the sprite.
    static let buildingShadowMargin: CGFloat = 2

    /// How far a building's baked shadow reaches from the cell's centre line, at any stage. The body is
    /// checked on its own: its plot spans the cell's full width on purpose.
    static func shadowHalfSpan(of recipe: Recipe, look: Look = .shipped) -> CGFloat {
        let centre = CGFloat(recipe.cell.widthPx) / 2
        return released {
            fitBuilds(of: recipe, look: look).flatMap { _, root in
                corners(of: root, castersOnly: true).filter { $0.y > 0.01 }
                    .map { abs(Projection.screen(shadow(of: $0), in: recipe.cell).x - centre) }
            }.max() ?? 0
        }
    }

    /// `recipe` in a cell wide enough for its shadow, in 16 pt steps, centred on the same anchor; a
    /// recipe that already fits keeps its cell.
    public static func roomForShadow(_ recipe: Recipe, look: Look = .shipped) -> Recipe {
        let needed = 2 * (shadowHalfSpan(of: recipe, look: look) + buildingShadowMargin)
        guard needed > CGFloat(recipe.cell.widthPx) else { return recipe }
        let width = Int((needed / 16).rounded(.up)) * 16
        let cell = recipe.cell
        return recipe.with(cell: SpriteCell(footprint: cell.footprint, rows: cell.rows, heightPx: cell.heightPx, widthPx: width))
    }

    /// `recipe` in a cell that holds what `look` builds. Cells are declared and sized for the classic look;
    /// another look's overhangs may need a wider or taller one, in the same 16 pt steps.
    public static func fitted(_ recipe: Recipe, look: Look) -> Recipe {
        guard look != .classic, !recipe.unit else { return recipe }
        let wide = roomForShadow(recipe, look: look)
        let top = released {
            fitBuilds(of: wide, look: look)
                .flatMap { corners(of: $0.root).map { Projection.screen($0, in: wide.cell).y } }.max() ?? 0
        }
        let height = Int((top / 16).rounded(.up)) * 16
        guard height > wide.cell.heightPx else { return wide }
        let cell = wide.cell
        return wide.with(cell: SpriteCell(footprint: cell.footprint, rows: cell.rows, heightPx: height, widthPx: cell.widthPx))
    }

    /// Human-readable problems, one per clipped edge; empty when the recipe fits at every stage.
    public static func problems(in recipe: Recipe, look: Look = .shipped) -> [String] {
        released {
            var problems: [String] = []
            let edgeTolerance = edgeTolerance(for: recipe)
            for (stage, root) in fitBuilds(of: recipe, look: look) {
                let world = corners(of: root, exact: recipe.unit)
                let casters = corners(of: root, castersOnly: true, exact: recipe.unit)
                if recipe.unit {
                    problems += unitProblems(recipe, stage, world, casters: casters)
                } else {
                    let shade = casters.filter { $0.y > 0.01 }.map { Projection.screen(shadow(of: $0), in: recipe.cell).x }
                    if let left = shade.min(), let right = shade.max(), left < 0 || right > CGFloat(recipe.cell.widthPx) {
                        let span = "\(Int(left))…\(Int(right)) pt"
                        problems.append("\(recipe.id) \(stage): shadow spans \(span) outside width \(recipe.cell.widthPx)")
                    }
                }
                let points = world.map { Projection.screen($0, in: recipe.cell) }
                let top = points.map(\.y).max() ?? 0
                let left = points.map(\.x).min() ?? 0
                let right = points.map(\.x).max() ?? 0
                if top > CGFloat(recipe.cell.heightPx) {
                    problems.append("\(recipe.id) \(stage): top at \(Int(top.rounded(.up))) pt exceeds cell height \(recipe.cell.heightPx)")
                }
                if left < -edgeTolerance || right > CGFloat(recipe.cell.widthPx) + edgeTolerance {
                    problems.append("\(recipe.id) \(stage): spans \(Int(left))…\(Int(right)) pt outside width \(recipe.cell.widthPx)")
                }
            }
            return problems
        }
    }
}
