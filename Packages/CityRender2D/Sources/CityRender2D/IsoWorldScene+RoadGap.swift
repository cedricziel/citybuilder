import CityCore
import Foundation
import SpriteKit

extension IsoWorldScene {
    func reconcileRoadGap() {
        if roadGapLayer.parent == nil {
            addChild(roadGapLayer)
        }
        roadGapLayer.show(roadGapProvider?())
    }
}

/// The road a building lacks: its own road and the one to reach lit, a ghost on every missing tile.
/// Over the night shade and the lit windows, under the status icons, so it takes neither night nor
/// season. Spec: `rendering-2_5d` / The missing road is drawn.
final class RoadGapLayerNode: SKNode {
    static let joinedRoadName = "road-gap-joined"
    static let ownRoadName = "road-gap-own"
    static let missingName = "road-gap-missing"
    static let blockedName = "road-gap-blocked"
    static let crossName = "road-gap-cross"

    static let joinedColour = SKColor(red: 1, green: 215 / 255, blue: 122 / 255, alpha: 0.6)
    static let ownColour = SKColor(white: 1, alpha: 0.5)
    static let missingColour = SKColor(red: 72 / 255, green: 184 / 255, blue: 1, alpha: 0.7)
    static let blockedColour = SKColor(red: 0.9, green: 0.24, blue: 0.2, alpha: 0.75)
    /// The dashed white edge and the dark line outside it: one of the two stands out on any ground.
    static let edgeColour = SKColor(white: 1, alpha: 1)
    static let underEdgeColour = SKColor(red: 20 / 255, green: 14 / 255, blue: 0, alpha: 0.85)

    private var drawn: RoadGap?

    override init() {
        super.init()
        zPosition = 98
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func show(_ gap: RoadGap?) {
        guard gap != drawn else { return }
        drawn = gap
        removeAllChildren()
        guard let gap else { return }
        light(gap.joinedRoad, colour: Self.joinedColour, soft: true, name: Self.joinedRoadName)
        light(gap.ownRoad, colour: Self.ownColour, soft: false, name: Self.ownRoadName)
        let blocked = Set(gap.blocked.map(\.tile))
        // One shape per look however long the way: shape nodes don't batch.
        add(Self.diamonds(gap.tiles, grownBy: 1.16), stroke: Self.underEdgeColour, width: 2.5, order: 1)
        add(Self.diamonds(gap.tiles.filter { !blocked.contains($0) }), fill: Self.missingColour, order: 2, name: Self.missingName)
        add(Self.diamonds(gap.tiles.filter(blocked.contains)), fill: Self.blockedColour, order: 2, name: Self.blockedName)
        add(Self.diamonds(gap.tiles).copy(dashingWithPhase: 0, lengths: [6, 3.5]), stroke: Self.edgeColour, width: 2, order: 3)
        let crosses = Self.crosses(gap.tiles.filter(blocked.contains))
        add(crosses, stroke: Self.underEdgeColour, width: 5, order: 4)
        add(crosses, stroke: Self.edgeColour, width: 2.5, order: 5, name: Self.crossName)
    }

    private func light(_ road: [TileCoordinate], colour: SKColor, soft: Bool, name: String) {
        guard !road.isEmpty else { return }
        let outline = IsoWorldScene.outlinePath(around: Set(road))
        add(outline, fill: colour, order: 0, name: name)
        guard soft else { return }
        add(outline, stroke: colour.withAlphaComponent(0.3), width: 6, order: 0)
    }

    private func add(
        _ path: CGPath, fill: SKColor = .clear, stroke: SKColor = .clear, width: CGFloat = 0,
        order: CGFloat, name: String? = nil
    ) {
        guard !path.isEmpty else { return }
        let node = SKShapeNode(path: path)
        node.name = name
        node.fillColor = fill
        node.strokeColor = stroke
        node.lineWidth = width
        node.lineJoin = .round
        node.zPosition = order * 0.01
        addChild(node)
    }

    private static func diamonds(_ tiles: [TileCoordinate], grownBy scale: CGFloat = 1) -> CGPath {
        let halfWidth = IsoMath.tileWidth / 2 * scale, halfHeight = IsoMath.tileHeight / 2 * scale
        let path = CGMutablePath()
        for tile in tiles {
            let centre = IsoMath.screenPoint(forTile: tile)
            path.addLines(between: [
                CGPoint(x: centre.x, y: centre.y + halfHeight),
                CGPoint(x: centre.x + halfWidth, y: centre.y),
                CGPoint(x: centre.x, y: centre.y - halfHeight),
                CGPoint(x: centre.x - halfWidth, y: centre.y)
            ])
            path.closeSubpath()
        }
        return path
    }

    private static func crosses(_ tiles: [TileCoordinate]) -> CGPath {
        let path = CGMutablePath()
        for centre in tiles.map(IsoMath.screenPoint(forTile:)) {
            for slope in [CGFloat(1), -1] {
                path.move(to: CGPoint(x: centre.x - 10, y: centre.y - 5 * slope))
                path.addLine(to: CGPoint(x: centre.x + 10, y: centre.y + 5 * slope))
            }
        }
        return path
    }
}
