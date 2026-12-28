import Foundation

/// What the roads beside a building not yet placed would do for it.
public enum RoadAccess: Equatable, Sendable {
    /// No road beside it.
    case none
    /// A road that doesn't lead to what the building needs.
    case cutOff
    case joined
}

public extension World {
    /// The road a `kind` anchored at `anchor` would have, nil for a kind
    /// that needs none. It agrees with what the built building would report.
    /// Spec: `platform-shells` / The placement bar names a missing road.
    ///
    /// A read-only query for a pending building: it walks the tiles around
    /// the footprint and the buildings, searches no way and keeps nothing
    /// for `anchor`, so it may be asked at every step of a drag.
    func roadAccess(for kind: BuildingKind, at anchor: TileCoordinate) -> RoadAccess? {
        guard Self.needsRoad(kind) else { return nil }
        let footprint = BuildingCatalog.spec(for: kind).footprint
        let roads = scannedRoads(anchor: anchor, footprint: footprint)
        guard roads.first != nil else { return RoadAccess.none }
        guard let stores = storesToReach(from: kind, at: anchor, along: roads) else { return .joined }
        return isBeside(roads, networks: roadNetworks(beside: stores)) ? .joined : .cutOff
    }
}

extension World {
    /// The kinds that are marked and reported while no road is beside them.
    static func needsRoad(_ kind: BuildingKind) -> Bool {
        kind != .road && kind != .ruins && !isPlanter(kind)
    }

    /// The stores a building's road must reach for it to report nothing,
    /// nil when any road will do.
    private func storesToReach(from kind: BuildingKind, at anchor: TileCoordinate, along roads: AccessRoads) -> [Building]? {
        let pending = Building(id: EntityID(raw: 0), kind: kind, anchor: anchor, state: .operational)
        switch kind {
        case .warehouse, .granary:
            return townStores()
        case .marketplace:
            return marketSuppliers(of: pending, roads: roads) { hubService() }
        case .house:
            return operationalHubs().filter { $0.owner == .player }
        case .port:
            let map = tileToIslandMap()
            let footprint = BuildingCatalog.spec(for: kind).footprint
            let island = Self.island(under: footprint, at: anchor, tileToIsland: map)
            let stores = goodsBuffers(of: .player).filter {
                $0.state == .operational && Self.portRouteKinds.contains($0.kind)
                    && islandFor(building: $0, tileToIsland: map) == island
            }
            // A colony's port loads what stands beside it.
            return stores.isEmpty ? nil : stores
        default:
            guard Self.activeRecipe(of: pending) != nil else { return nil }
            return goodsBuffers(of: .player).filter { $0.state == .operational }
        }
    }
}
