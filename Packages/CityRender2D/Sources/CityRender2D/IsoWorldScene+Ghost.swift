import CityCore
import SpriteKit

extension IsoWorldScene {
    /// What the ghost shows, on which tile, and whether it may stand there.
    public struct GhostState {
        public let item: BuildItem
        public let tile: TileCoordinate
        public let valid: Bool
        public init(item: BuildItem, tile: TileCoordinate, valid: Bool) {
            self.item = item; self.tile = tile; self.valid = valid
        }

        public init(kind: BuildingKind, tile: TileCoordinate, valid: Bool) {
            self.init(item: .building(kind), tile: tile, valid: valid)
        }
    }

    /// Shows the building about to be placed on its tile, green where it fits and red where it doesn't.
    func reconcileGhost(with snapshot: WorldSnapshot) {
        guard let ghost = ghostProvider?() else {
            ghostNode?.removeFromParent()
            ghostNode = nil
            return
        }
        let picture = ghostPicture(of: ghost, in: snapshot)
        let texture = textureOrPlaceholder(named: picture)
        let node = ghostNode ?? SKSpriteNode(texture: texture)
        node.texture = texture
        // A decoration says what it was drawn from, as the placed pieces do.
        node.userData = if case .decoration = ghost.item { [Self.textureNameKey: picture] } else { nil }
        // Sprites differ in size (a wide cell fits a long shadow), so the ghost takes each texture's own.
        node.size = texture.size()
        node.anchorPoint = CGPoint(x: 0.5, y: 0)
        let halfH = IsoMath.tileHeight / 2
        let footprint = ghost.item.footprint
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

    /// A decoration's picture has the joins it will have where it is held. A building's is its own.
    private func ghostPicture(of ghost: GhostState, in snapshot: WorldSnapshot) -> String {
        switch ghost.item {
        case let .building(kind):
            // A shore building has no facing-free sprite: show the facing it would get there.
            let shore = ShoreOrientationMath.ghostTextureName(kind: kind, anchor: ghost.tile, terrain: snapshot.terrain(at:))
            // A road to be placed shows the tile of the season, like the roads it will join.
            return shore ?? roadPicture(SpriteAtlas.buildingName(for: kind, coord: ghost.tile))
        case let .decoration(kind):
            _ = roadLinks(for: snapshot)
            let planner = DecorPlanner(layer: snapshot.decorations, roads: roadLinkCache.roads, townCenter: roadLinkCache.townCenter)
            let picture = planner.picture(of: kind, at: ghost.tile)
            guard showsSnow, let winter = DecorArt.winterName(for: picture), hasSprite(winter) else { return picture }
            return winter
        }
    }
}
