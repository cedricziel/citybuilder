import CityCore
import Foundation

/// What a building reaches, while placing and selecting. Spec:
/// `rendering-2_5d` / Areas of effect while placing and selecting, and
/// `platform-shells` / Count capsule over the ghost.
struct AreaOfEffectCache {
    struct Source: Equatable {
        let kind: BuildingKind
        let anchor: TileCoordinate
        let owner: Owner
        let placing: Bool
    }

    /// Nil for the area a blight or fever threatens, or under a red ghost.
    let source: Source?
    let hasGhost: Bool
    let tick: UInt64
    let area: AreaOfEffect?
}

public extension GameSession {
    /// What the ghost reaches, else, with the inspect tool, what the
    /// selected building reaches, else what a warned or running blight or
    /// fever threatens. Asked again at most once per tick and site, as a
    /// mine's sites take a placement check each.
    func areaOfEffect() -> AreaOfEffect? {
        // Roads and decorations a demolish drag marks, until the confirmation is answered.
        let stretch = demolishRequest.flatMap { $0.kind == .road ? $0.tiles + $0.pieces : nil } ?? markedRoads + markedPieces
        if !stretch.isEmpty { return AreaOfEffect(tiles: Set(stretch), targets: stretch, count: nil, style: .threat) }
        let source = areaOfEffectSource()
        let hasGhost = ghostSite() != nil
        if let cache = areaOfEffectCache, cache.source == source, cache.hasGhost == hasGhost, cache.tick == world.tickCount {
            return cache.area
        }
        // A red ghost shows no area at all, not the threat behind it.
        // A selected building with no reach of its own still shows the threat.
        let own = source.flatMap { world.areaOfEffect(of: $0.kind, at: $0.anchor, owner: $0.owner, placing: $0.placing) }
        let area = own ?? (hasGhost ? nil : world.threatenedArea())
        areaOfEffectCache = AreaOfEffectCache(source: source, hasGhost: hasGhost, tick: world.tickCount, area: area)
        return area
    }

    /// The count capsule over the ghost, while the ghost stands where its
    /// building could be placed and the building has something to count.
    var areaCountCapsule: AreaCountCapsuleModel? {
        if rowDrag != nil { return rowLabel }
        guard let site = ghostSite(), let kind = site.item.building, isValidPlacement(kind, at: site.tile),
              let count = areaOfEffect()?.count,
              let text = AreaCountCapsuleModel.text(kind: kind, count: count)
        else { return nil }
        return AreaCountCapsuleModel(
            text: text, tone: AreaCountCapsuleModel.tone(kind: kind, count: count), kind: kind, anchor: site.tile
        )
    }

    /// The tile the inspector shows, while the inspect tool is armed.
    var inspectedTile: TileCoordinate? {
        selectedTool == .inspect ? selectedTile : nil
    }

    internal func areaOfEffectSource() -> AreaOfEffectCache.Source? {
        if let site = ghostSite() {
            // A red ghost shows no catchment, as it shows no count; a mine's sites still point the way.
            // A decoration reaches nothing.
            guard let kind = site.item.building, kind.catchmentRadius == nil || isValidPlacement(kind, at: site.tile) else { return nil }
            return AreaOfEffectCache.Source(kind: kind, anchor: site.tile, owner: .player, placing: true)
        }
        guard let tile = inspectedTile, let id = world.occupiedTiles[tile],
              let building = world.buildings[id]
        else { return nil }
        return AreaOfEffectCache.Source(kind: building.kind, anchor: building.anchor, owner: building.owner, placing: false)
    }
}

/// The capsule over the ghost: what its site reaches, and how worried
/// to look about it.
public struct AreaCountCapsuleModel: Equatable, Sendable {
    public enum Tone: Equatable, Sendable {
        /// Enough to work with: plain glass.
        case neutral
        /// Some, but the building will soon idle: amber.
        case low
        /// Nothing in reach: red. Placing stays allowed.
        case none
        /// What a row will place: green.
        case placing
    }

    /// Below this many tiles in reach, a catchment reads low.
    public static let lowBelow = 5

    public let text: String
    public let tone: Tone
    public let item: BuildItem
    public let anchor: TileCoordinate

    public init(text: String, tone: Tone, item: BuildItem, anchor: TileCoordinate) {
        self.text = text
        self.tone = tone
        self.item = item
        self.anchor = anchor
    }

    public init(text: String, tone: Tone, kind: BuildingKind, anchor: TileCoordinate) {
        self.init(text: text, tone: tone, item: .building(kind), anchor: anchor)
    }

    /// "18 trees in reach", "12 open grass in reach" or "Mine site: 4 rock
    /// tiles"; nil for a kind that counts nothing.
    public static func text(kind: BuildingKind, count: Int) -> String? {
        switch kind {
        case .lumberjackHut: return count == 0 ? GameText.string("aoe.noTrees") : GameText.string("aoe.trees", count)
        case .forester: return count == 0 ? GameText.string("aoe.noGrass") : GameText.string("aoe.grass", count)
        default: if kind.catchmentRadius != nil { return nil }
        }
        guard let terrain = BuildingCatalog.spec(for: kind).requiredTerrain?.terrain else { return nil }
        let ground = terrain == .mountain ? GameText.string("terrain.rock") : terrain.localizedName
        return GameText.string("aoe.site", kind.displayName, count, ground)
    }

    public static func tone(kind: BuildingKind, count: Int) -> Tone {
        guard kind.catchmentRadius != nil else { return .neutral }
        switch count {
        case 0: return .none
        case ..<lowBelow: return .low
        default: return .neutral
        }
    }
}
