import Foundation

/// The placement rules behind `canPlace`, split so callers that check
/// many candidates in one go (the rival AI) look the island map up once.
extension World {
    /// Every placement rule except materials: island owner, culture,
    /// research, uniqueness, bounds, occupancy, terrain, shore and climate.
    func siteRejection(
        _ kind: BuildingKind,
        at anchor: TileCoordinate,
        for owner: Owner,
        tileToIsland: [TileCoordinate: IslandID]
    ) -> PlacementRejection? {
        let spec = BuildingCatalog.spec(for: kind)
        let tiles = spec.footprint.tiles(anchor: anchor)
        let rejection = foreignIslandRejection(tiles: tiles, for: owner, tileToIsland: tileToIsland)
            ?? researchOrTerrainRejection(kind, tiles: tiles, for: owner)
            ?? uniquenessRejection(kind, for: owner)
        if let rejection {
            return rejection
        }
        var landCount = 0
        var waterCount = 0
        for tile in tiles {
            guard contains(tile) else { return .outOfBounds }
            if occupiedTiles[tile] != nil { return .tileOccupied }
            if terrain(at: tile) == .mountain, !mayUseRock(kind) { return .rockKeptForMines }
            if terrain(at: tile) == .water {
                guard spec.shorePlacement != nil else { return .terrainNotBuildable }
                waterCount += 1
            } else {
                landCount += 1
            }
        }
        if let shore = spec.shorePlacement {
            if landCount < shore.minLandTiles { return .shoreRequiresLandTile }
            if waterCount < shore.minWaterTiles { return .shoreRequiresWaterTile }
        }
        return climateRejection(kind, tiles: tiles, tileToIsland: tileToIsland)
    }

    /// Rock near a town may be its only mine site, long before the player
    /// knows about mines. Shore buildings may use it: a rocky coast may hold
    /// the only port site.
    private func mayUseRock(_ kind: BuildingKind) -> Bool {
        let spec = BuildingCatalog.spec(for: kind)
        return kind == .road || spec.shorePlacement != nil || spec.requiredTerrain?.terrain == .mountain
    }

    /// Rejects a building whose island can neither supply nor produce
    /// its materials.
    func materialRejection(
        _ kind: BuildingKind,
        at anchor: TileCoordinate,
        for owner: Owner,
        tileToIsland: [TileCoordinate: IslandID]
    ) -> PlacementRejection? {
        let cost = materialCost(of: kind, for: owner)
        guard !cost.isEmpty else { return nil }
        let island = islandID(for: kind, at: anchor, tileToIsland: tileToIsland)
        let shortfall = materialShortfall(cost: cost, island: island, tileToIsland: tileToIsland)
        return shortfall.isEmpty ? nil : .insufficientMaterials(shortfall)
    }

    /// The materials `kind` costs `owner`. Wood producers cost no one any
    /// materials (`add-forestry` D4). A rival's port costs none either: it
    /// has no road, so no carrier could bring them, and a rival's stock
    /// rarely holds them all at once (`add-rival-trade` D1). Nor does a
    /// rival's first sawmill: residents eat planks, and a town whose last
    /// plank went before it had a sawmill could never make another
    /// (`rival-ai-viability` D2).
    func materialCost(of kind: BuildingKind, for owner: Owner) -> [Good: Int] {
        guard owner != .player else { return BuildingCatalog.spec(for: kind).materialCost }
        let firstSawmill = kind == .sawmill && !buildings.values.contains { $0.owner == owner && $0.kind == .sawmill }
        return kind == .port || firstSawmill ? [:] : BuildingCatalog.spec(for: kind).materialCost
    }
}
