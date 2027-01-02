import CityCore

// The road is offered while building: the placement bar and the tool strip name a missing road,
// the gap view opens after placing, and an idle building speaks up. Spec: `platform-shells`
// (`offer-the-road-while-building`).

/// What the roads do at the pending building's place. It is asked again only when the building,
/// the roads or the player's buildings change, not on every tick or frame.
struct RoadAccessCache {
    private struct Key: Equatable {
        let kind: BuildingKind
        let anchor: TileCoordinate
        let roads: UInt64
        let buildings: Int
    }

    private(set) var asks = 0
    private var key: Key?
    private var access: RoadAccess?

    mutating func access(for kind: BuildingKind, at anchor: TileCoordinate, in world: World) -> RoadAccess? {
        let asked = Key(kind: kind, anchor: anchor, roads: world.roadGraph.generation, buildings: world.playerBuildingsFingerprint)
        if asked != key {
            key = asked
            access = world.roadAccess(for: kind, at: anchor)
            asks += 1
        }
        return access
    }
}

extension World {
    /// Changes when one of the player's buildings comes, goes or changes state. A rival's don't
    /// count: a way never crosses another town's island, and its buildings change all the time.
    var playerBuildingsFingerprint: Int {
        buildings.values.reduce(into: 0) { sum, each in
            guard each.owner == .player else { return }
            var hasher = Hasher()
            hasher.combine(each.id)
            hasher.combine(each.state)
            sum ^= hasher.finalize()
        }
    }
}

extension BuildingIssue {
    /// A missing road causes it.
    var isRoadProblem: Bool {
        switch self {
        case .noRoad, .noRouteToStorage, .noRoadToMarket, .noRoadToTown, .nothingToStock: true
        default: false
        }
    }
}

/// Session-local, never saved.
struct RoadOffer {
    /// What the bar last placed, until the next tick puts it on the map.
    var site: (kind: BuildingKind, anchor: TileCoordinate)?
    /// The player closed an offered view; none opens again until the tray is closed.
    var isRefused = false
    var access = RoadAccessCache()
    /// Since which tick each of the player's buildings has had a road problem.
    var problemSince: [EntityID: UInt64] = [:]
    /// The way to each building a note card may name.
    var ways: [EntityID: RoadGapCache] = [:]
    /// The buildings a card has named, and the tick of the last one.
    var named: Set<EntityID> = []
    var lastNote: UInt64?
}

extension GameSession {
    /// Ticks a building stands with a road problem before a card names it, and between two cards:
    /// one season.
    static let idleNoteTicks: UInt64 = 600

    var roadAccessAsks: Int {
        roadOffer.access.asks
    }

    /// The amber line for a `kind` that may be placed at `anchor`; nil when it has its road.
    func roadLine(for kind: BuildingKind, at anchor: TileCoordinate) -> String? {
        switch roadOffer.access.access(for: kind, at: anchor, in: world) {
        case .some(.none): GameText.string("placement.bar.noRoad")
        case .cutOff: Self.cutOffLine(for: kind)
        case .joined, nil: nil
        }
    }

    private static func cutOffLine(for kind: BuildingKind) -> String {
        switch kind {
        case .warehouse, .granary: GameText.string("placement.bar.cutOff.store")
        case .marketplace: GameText.string("placement.bar.cutOff.market")
        default: GameText.string("placement.bar.cutOff")
        }
    }

    /// The tool strip's line, for a site the player chose: the pending building, else the pointer's
    /// tile. The iPhone's bar says it itself.
    func armedRoadLine(idiom: HUDIdiom) -> String? {
        guard idiom != .phone, let (item, tile) = ghostSite(), let kind = item.building, placementRefusal(kind, at: tile) == nil
        else { return nil }
        return roadLine(for: kind, at: tile)
    }

    /// The lines the tool strip keeps room for while the armed building needs a road.
    func roadLineReserve(idiom: HUDIdiom) -> [String] {
        // Whatever the site: the answer is nil only for a kind that needs no road.
        guard idiom != .phone, case let .place(kind) = selectedTool,
              world.roadAccess(for: kind, at: TileCoordinate(x: 0, y: 0)) != nil
        else { return [] }
        return [GameText.string("placement.bar.noRoad"), Self.cutOffLine(for: kind)]
    }

    /// Opens the gap view for what the bar has just placed, if it stands without its road and the
    /// way can be built and paid for now.
    func offerRoad() {
        guard let site = roadOffer.site else { return }
        roadOffer.site = nil
        guard !roadOffer.isRefused, !isGameOver, !isPlacementPending, !isCovered, routeAuthoring == nil, selectedTile == nil,
              let id = world.occupiedTiles[site.anchor], world.buildings[id]?.kind == site.kind,
              let gap = roadGapCache.gap(of: id, in: world), !gap.tiles.isEmpty, gap.blocked.isEmpty,
              world.economy.balance >= gap.cost
        else { return }
        pendingRoadGap = PendingRoadGap(building: id, gap: gap, isOffered: true)
    }

    func trackRoadProblems(in snapshot: WorldSnapshot) {
        var troubled = Set(snapshot.roadDisconnectedBuildings)
        troubled.formUnion(snapshot.buildingIssues.filter(\.value.isRoadProblem).keys)
        troubled = troubled.filter { snapshot.buildings[$0]?.owner == .player }
        roadOffer.problemSince = Dictionary(uniqueKeysWithValues: troubled.map { ($0, roadOffer.problemSince[$0] ?? world.tickCount) })
        roadOffer.ways = roadOffer.ways.filter { troubled.contains($0.key) }
    }

    /// The building a card names now: a season without a road, a farm first, then the one that
    /// has waited longest. Nil while none is due or has a way to show.
    func nameIdleBuilding() -> EntityID? {
        let now = world.tickCount
        guard !isGameOver, !isPlacementPending, roadOffer.lastNote.map({ now - $0 >= Self.idleNoteTicks }) ?? true else { return nil }
        let due = roadOffer.problemSince
            .filter { now - $0.value >= Self.idleNoteTicks && !roadOffer.named.contains($0.key) }
            .map { (isOther: world.buildings[$0.key]?.kind != .farm, since: $0.value, id: $0.key) }
            .sorted { ($0.isOther ? 1 : 0, $0.since, $0.id.raw) < ($1.isOther ? 1 : 0, $1.since, $1.id.raw) }
        guard let id = due.map(\.id).first(where: { wayToShow(to: $0) != nil }) else { return nil }
        roadOffer.named.insert(id)
        roadOffer.lastNote = now
        return id
    }

    func wayToShow(to building: EntityID) -> RoadGap? {
        guard let gap = roadOffer.ways[building, default: RoadGapCache()].gap(of: building, in: world), !gap.tiles.isEmpty
        else { return nil }
        return gap
    }

    /// Nil once the building has its road, or is gone.
    func idleNote(_ id: EntityID, in snapshot: WorldSnapshot) -> SailingNote? {
        guard roadOffer.problemSince[id] != nil, let building = world.buildings[id], wayToShow(to: id) != nil else { return nil }
        let text = if !snapshot.roadDisconnectedBuildings.contains(id) {
            GameText.string("note.idle.cutOff")
        } else if building.kind == .farm {
            GameText.string("note.idle.farm")
        } else {
            GameText.string("note.idle.text")
        }
        return SailingNote(
            kind: .idleBuilding(id, building.kind),
            title: GameText.string("note.idle.title", BuildTool.place(building.kind).displayName),
            text: text
        )
    }
}
