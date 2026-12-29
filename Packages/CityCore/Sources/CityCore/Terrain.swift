import Foundation

/// Terrain classification of a single tile. Per spec `world-terrain`.
public enum TerrainType: String, CaseIterable, Codable, Sendable {
    case grass
    case forest
    case beach
    case water
    case mountain
}

/// Integer tile coordinate. Per spec `world-terrain` ("Coordinates are integer").
public struct TileCoordinate: Hashable, Codable, Sendable {
    public let x: Int
    public let y: Int

    public init(x: Int, y: Int) {
        self.x = x
        self.y = y
    }
}

/// Why a placement attempt was rejected. The `code` property doubles
/// as a stable error string for logging.
public enum PlacementRejection: Hashable, Sendable {
    case outOfBounds
    case terrainNotBuildable
    case tileOccupied
    /// Shore-placement building's footprint covered no land tiles
    /// (spec `buildings-and-construction` / Shore-placement rule).
    case shoreRequiresLandTile
    /// Shore-placement building's footprint covered no water tiles.
    case shoreRequiresWaterTile
    /// Island's goods-buffer stockpiles cannot supply the building's
    /// `materialCost`. Carries the per-good shortfall (need − have)
    /// for every good that came up short. Spec: `buildings-and-construction`
    /// / Placement rejected when island materials are short.
    case insufficientMaterials([Good: Int])
    /// Too few footprint tiles of the building's required terrain.
    case needsTerrain(TerrainType)
    /// A footprint tile is rock, kept for mines. Spec:
    /// `buildings-and-construction` / Rock is kept for mines.
    case rockKeptForMines
    /// The building's tech is not researched yet. Spec: `research`.
    case locked(Tech)
    /// A later tech replaced this building. Spec: `historical-ages` /
    /// Obsolete buildings.
    case obsolete(Tech)
    /// The building belongs to another culture. Spec: `culture-content`
    /// / Culture-only buildings.
    case wrongCulture(Culture)
    /// The owner already has this one-per-city building, under
    /// construction or operational. Spec: `buildings-and-construction`
    /// / One monument per city.
    case alreadyBuilt(BuildingKind)
    /// A land tile lies on an island owned by someone else, named here.
    /// Spec: `buildings-and-construction` / Placement on another owner's
    /// island is rejected.
    case foreignIsland(Owner)
    /// A land tile lies on an island still to settle. Spec:
    /// `island-settlement` / Islands that belong to nobody.
    case nobodyLives(on: IslandID)
    /// The chapter closes this building. Spec: `campaigns` / Chapter build
    /// lists.
    case closed
    /// The garden needs the other climate than that island's. Spec:
    /// `world-terrain` / Garden climates.
    case wrongClimate(BuildingKind, on: IslandID)

    /// Stable string code suitable for logging and analytics.
    public var code: String {
        switch self {
        case .outOfBounds: "out_of_bounds"
        case .terrainNotBuildable: "terrain_not_buildable"
        case .tileOccupied: "tile_occupied"
        case .shoreRequiresLandTile: "shore_requires_land_tile"
        case .shoreRequiresWaterTile: "shore_requires_water_tile"
        case .insufficientMaterials: "insufficient_materials"
        case .needsTerrain: "needs_terrain"
        case .rockKeptForMines: "rock_kept_for_mines"
        case .locked: "locked"
        case .obsolete: "obsolete"
        case .wrongCulture: "wrong_culture"
        case .alreadyBuilt: "already_built"
        case .foreignIsland: "foreign_island"
        case .nobodyLives: "nobody_lives"
        case .closed: "closed"
        case .wrongClimate: "wrong_climate"
        }
    }
}

public enum PlacementResult: Hashable, Sendable {
    case allowed
    case rejected(PlacementRejection)
}
