import CityCore
import SpriteKit

extension IsoWorldScene {
    /// What the ghost shows, on which tile, and whether it may stand there.
    public struct GhostState {
        public let item: BuildItem
        public let tile: TileCoordinate
        public let valid: Bool
        /// The tiles of a row being dragged, shown in place of the single ghost.
        public let row: [TileCoordinate]
        public init(item: BuildItem, tile: TileCoordinate, valid: Bool, row: [TileCoordinate] = []) {
            self.item = item; self.tile = tile; self.valid = valid; self.row = row
        }

        public init(kind: BuildingKind, tile: TileCoordinate, valid: Bool) {
            self.init(item: .building(kind), tile: tile, valid: valid)
        }
    }

    /// Shows the building about to be placed on its tile, green where it fits and red where it doesn't,
    /// or every piece of a row being dragged.
    func reconcileGhost(with snapshot: WorldSnapshot) {
        let ghost = ghostProvider?()
        reconcileRowGhosts(of: ghost, in: snapshot)
        guard let ghost, ghost.row.isEmpty else {
            ghostNode?.removeFromParent()
            ghostNode = nil
            return
        }
        let node = ghostNode ?? SKSpriteNode()
        dress(node, as: ghost, at: ghost.tile, in: snapshot)
        if ghostNode == nil {
            ghostNode = node
            addChild(node)
        }
    }

    private func reconcileRowGhosts(of ghost: GhostState?, in snapshot: WorldSnapshot) {
        let row = Set(ghost?.row ?? [])
        for (tile, node) in rowGhostNodes where !row.contains(tile) {
            node.removeFromParent()
            rowGhostNodes[tile] = nil
        }
        guard let ghost else { return }
        for tile in row {
            let node = rowGhostNodes[tile] ?? SKSpriteNode()
            dress(node, as: ghost, at: tile, in: snapshot)
            // The nearer of two pieces covers the farther one.
            node.zPosition += CGFloat(tile.x + tile.y) / 1000
            if rowGhostNodes[tile] == nil {
                rowGhostNodes[tile] = node
                addChild(node)
            }
        }
    }

    private func dress(_ node: SKSpriteNode, as ghost: GhostState, at tile: TileCoordinate, in snapshot: WorldSnapshot) {
        let picture = ghostPicture(of: ghost, at: tile, in: snapshot)
        let texture = textureOrPlaceholder(named: picture)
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
        let tileScreen = IsoMath.screenPoint(forTile: tile)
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
    }

    /// A decoration's picture has the joins it will have where it is held. A building's is its own.
    private func ghostPicture(of ghost: GhostState, at tile: TileCoordinate, in snapshot: WorldSnapshot) -> String {
        switch ghost.item {
        case let .building(kind):
            // A shore building has no facing-free sprite: show the facing it would get there.
            let shore = ShoreOrientationMath.ghostTextureName(kind: kind, anchor: tile, terrain: snapshot.terrain(at:))
            // A road to be placed shows the tile of the season, like the roads it will join.
            return shore ?? roadPicture(SpriteAtlas.buildingName(for: kind, coord: tile))
        case let .decoration(kind):
            _ = roadLinks(for: snapshot)
            let planner = DecorPlanner(
                layer: snapshot.decorations, roads: roadLinkCache.roads, townCenter: roadLinkCache.townCenter,
                planned: (kind, Set(ghost.row))
            )
            let picture = inCulture(planner.picture(of: kind, at: tile), snapshot.culture)
            guard showsSnow, let winter = DecorArt.winterName(for: picture), hasSprite(winter) else { return picture }
            return winter
        }
    }
}
