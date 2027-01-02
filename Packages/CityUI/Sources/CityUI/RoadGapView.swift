import CityCore
import Foundation

/// The road a building lacks, on screen and waiting for the check. Session-local, as a pending
/// building is. Spec: `platform-shells` / The gap view builds the missing road.
public struct PendingRoadGap: Equatable, Sendable {
    public let building: EntityID
    public internal(set) var gap: RoadGap
    /// It opened by itself after placing.
    var isOffered = false

    /// The ghosts and the road's two ends, which the camera keeps in view. None when too far.
    var framedTiles: [TileCoordinate] {
        guard let first = gap.tiles.first, let last = gap.tiles.last else { return [] }
        func end(of road: [TileCoordinate], at tile: TileCoordinate) -> [TileCoordinate] {
            Array(road.filter { abs($0.x - tile.x) + abs($0.y - tile.y) == 1 }.prefix(1))
        }
        return end(of: gap.ownRoad, at: first) + gap.tiles + end(of: gap.joinedRoad, at: last)
    }
}

/// The last search for a way. It runs when the building, the roads or the buildings change, not
/// on every tick or frame: it takes several milliseconds.
struct RoadGapCache {
    private struct Key: Equatable {
        let building: EntityID
        let roads: UInt64
        let buildings: Int
    }

    private(set) var searches = 0
    private var key: Key?
    private var gap: RoadGap?

    mutating func gap(of building: EntityID, in world: World) -> RoadGap? {
        let asked = Key(building: building, roads: world.roadGraph.generation, buildings: world.playerBuildingsFingerprint)
        if asked != key {
            key = asked
            gap = world.roadGap(of: building)
            searches += 1
        }
        return gap
    }

    /// The next question searches again.
    mutating func forget() {
        key = nil
    }
}

public extension GameSession {
    /// A building or a road gap waits for its check.
    var isPlacementPending: Bool {
        pendingPlacement != nil || pendingRoadGap != nil
    }
}

extension GameSession {
    var roadGapSearches: Int {
        roadGapCache.searches
    }

    /// `card` has a road notice and there is a way to show for it.
    func offersRoadGap(on card: InspectorViewModel) -> Bool {
        !isGameOver && roadGapOffer != nil && card.hasRoadNotice
    }

    /// Asks for the way of the open view, or of the inspected building.
    func refreshRoadGap() {
        if isGameOver { return pendingRoadGap = nil }
        if let pending = pendingRoadGap {
            // A closed gap ends the view.
            guard let gap = roadGapCache.gap(of: pending.building, in: world) else { return pendingRoadGap = nil }
            if gap != pending.gap { pendingRoadGap?.gap = gap }
            return
        }
        let inspected = inspectedTile.flatMap { world.occupiedTiles[$0] }
        let offer = inspected.flatMap { roadGapCache.gap(of: $0, in: world) == nil ? nil : $0 }
        if offer != roadGapOffer { roadGapOffer = offer }
    }

    /// The card's "Show me": the card closes and the gap view opens.
    func showRoadGap() {
        guard offersRoadGap(on: inspector), let building = roadGapOffer, let gap = roadGapCache.gap(of: building, in: world) else { return }
        UISounds.play(.tap)
        openRoadGap(to: building, gap)
    }

    /// The gap view takes the place of a card or a pending building.
    func openRoadGap(to building: EntityID, _ gap: RoadGap) {
        pendingPlacement = nil
        selectedTile = nil
        pendingRoadGap = PendingRoadGap(building: building, gap: gap)
    }

    /// Why the check would not build the gap: the first blocked tile, or the money.
    var roadGapRefusal: PlacementRefusal? {
        guard let gap = pendingRoadGap?.gap else { return nil }
        if let blocked = gap.blocked.first {
            return .turnedDown(blocked.reason, placing: .building(.road), at: blocked.tile, in: world)
        }
        return world.economy.balance >= gap.cost ? nil : .noMoney
    }

    /// Lays every missing tile as one undo step and leaves. Nothing is built unless all of it can be.
    func confirmRoadGap() {
        guard let pending = pendingRoadGap else { return }
        if isGameOver { return pendingRoadGap = nil }
        if let refusal = roadGapRefusal { return refuse(refusal) }
        guard !pending.gap.tiles.isEmpty else { return }
        // Something the search does not watch, such as a new tree, may be in the way by now.
        if let refusal = pending.gap.tiles.lazy.compactMap({ self.placementRefusal(.road, at: $0) }).first {
            refuse(refusal)
            roadGapCache.forget()
            return refreshRoadGap()
        }
        beginDragUndoStep()
        for tile in pending.gap.tiles {
            let command = Command.place(.road, at: tile)
            if !world.pendingCommands.contains(command) { enqueue(command) }
        }
        endDragUndoStep()
        haptics.play(.placed)
        pendingRoadGap = nil
    }

    /// The bar's content for the gap view.
    var roadGapBar: PlacementBarContent? {
        guard let pending = pendingRoadGap else { return nil }
        let gap = pending.gap
        let next = pending.isOffered ? GameText.string("roadGap.next") : nil
        let note = Self.roadGapNote(to: gap.target.kind)
        let count = gap.tiles.count
        let isOpenWay = !gap.tiles.isEmpty && gap.blocked.isEmpty
        let title = if gap.tiles.isEmpty {
            GameText.string("roadGap.tooFar")
        } else if !gap.blocked.isEmpty {
            GameText.string("roadGap.blocked")
        } else if count == 1 {
            GameText.string("roadGap.missing.one")
        } else {
            GameText.string("roadGap.missing.many", count)
        }
        return PlacementBarContent(
            item: .building(.road),
            name: title,
            price: isOpenWay ? HUDViewModel.formatMoney(gap.cost) : "",
            materials: [],
            reason: roadGapRefusal?.message(in: world),
            nextLine: next,
            note: note,
            offersOthers: false,
            confirmKey: "roadGap.build",
            refusesConfirm: gap.tiles.isEmpty,
            spoken: [next, isOpenWay ? Self.spokenRoadGap(title, note, cost: gap.cost) : "\(title) \(note)"]
                .compactMap(\.self).joined(separator: ". ")
        )
    }

    private static func spokenRoadGap(_ title: String, _ note: String, cost: Int64) -> String {
        GameText.string("a11y.roadGap", title, note, GameText.string("count.dollar", Int(cost)))
    }

    /// Where the way leads, for the kinds that hold a town's goods.
    private static func roadGapNote(to target: BuildingKind) -> String {
        switch target {
        case .granary: GameText.string("roadGap.to.granary")
        case .marketplace: GameText.string("roadGap.to.marketplace")
        case .port: GameText.string("roadGap.to.port")
        case .warehouse: GameText.string("roadGap.to.warehouse")
        default: GameText.string("roadGap.to.townCenter")
        }
    }
}
