import CityCore
import SpriteKit

extension IsoWorldScene {
    /// Shows the building about to be placed on its tile, green where it fits and red where it doesn't.
    func reconcileGhost(with snapshot: WorldSnapshot) {
        guard let ghost = ghostProvider?() else {
            ghostNode?.removeFromParent()
            ghostNode = nil
            return
        }
        // A shore building has no facing-free sprite: show the facing it would get there.
        let shore = ShoreOrientationMath.ghostTextureName(kind: ghost.kind, anchor: ghost.tile, terrain: snapshot.terrain(at:))
        // A road to be placed shows the tile of the season, like the roads it will join.
        let texture = textureOrPlaceholder(named: shore ?? roadPicture(SpriteAtlas.buildingName(for: ghost.kind, coord: ghost.tile)))
        let node = ghostNode ?? SKSpriteNode(texture: texture)
        node.texture = texture
        // Sprites differ in size (a wide cell fits a long shadow), so the ghost takes each texture's own.
        node.size = texture.size()
        node.anchorPoint = CGPoint(x: 0.5, y: 0)
        let halfH = IsoMath.tileHeight / 2
        let footprint = BuildingCatalog.spec(for: ghost.kind).footprint
        let footprintH = CGFloat(footprint.height)
        let footprintW = CGFloat(footprint.width)
        let tileScreen = IsoMath.screenPoint(forTile: ghost.tile)
        node.position = CGPoint(
            x: tileScreen.x + (footprintW - footprintH) * IsoMath.tileWidth / 4,
            y: tileScreen.y - halfH * (footprintW + footprintH - 1)
        )
        node.zPosition = 1000 // always on top
        node.alpha = 0.5
        node.color = ghost.valid
            ? SKColor(red: 0.4, green: 1.0, blue: 0.4, alpha: 1)
            : SKColor(red: 1.0, green: 0.3, blue: 0.3, alpha: 1)
        node.colorBlendFactor = 0.55
        if ghostNode == nil {
            ghostNode = node
            addChild(node)
        }
    }
}
