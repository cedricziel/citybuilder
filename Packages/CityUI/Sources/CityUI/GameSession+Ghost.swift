import CityCore
import Foundation

extension GameSession {
    /// Ghost preview state derived from the armed tool + hovered tile.
    /// `valid` runs the same canPlace check the simulation will use at
    /// the tick boundary, so the green / red tint matches reality.
    /// A pending placement overrides the hover.
    public func ghostState() -> GhostPreview? {
        if let row = rowDrag {
            guard let first = row.anchors.first else { return nil }
            return GhostPreview(item: .decoration(row.kind), tile: first, valid: true, row: row.anchors)
        }
        return ghostSite().map { ghostPreview($0.item, tile: $0.tile) }
    }

    /// What the ghost shows and where: the pending placement, else
    /// the armed building or decoration at the hovered tile.
    func ghostSite() -> (item: BuildItem, tile: TileCoordinate)? {
        if let pending = pendingPlacement { return (pending.item, pending.anchor) }
        guard let tile = hoveredTile else { return nil }
        return switch selectedTool {
        case let .place(kind): (.building(kind), tile)
        case let .decorate(kind): (.decoration(kind), tile)
        case .inspect, .demolish: nil
        }
    }

    private func ghostPreview(_ item: BuildItem, tile: TileCoordinate) -> GhostPreview {
        GhostPreview(
            item: item, tile: tile, valid: isValidPlacement(item, at: tile),
            costBreakdown: item.building.flatMap { costBreakdown(for: $0, anchor: tile) }
        )
    }

    /// Whether the player may place `item` at `tile` and can pay for it,
    /// the ghost's green tint.
    func isValidPlacement(_ item: BuildItem, at tile: TileCoordinate) -> Bool {
        placementRefusal(item, at: tile) == nil
    }

    func isValidPlacement(_ kind: BuildingKind, at tile: TileCoordinate) -> Bool {
        isValidPlacement(.building(kind), at: tile)
    }

    /// Why the world would turn down `item` at `tile` right now, nil when
    /// it would build it. Covers the money the simulation charges too.
    func placementRefusal(_ item: BuildItem, at tile: TileCoordinate) -> PlacementRefusal? {
        switch item {
        case let .building(kind):
            if case let .rejected(reason) = world.canPlace(kind, at: tile) {
                return .turnedDown(reason, placing: item, at: tile, in: world)
            }
        case let .decoration(kind):
            switch world.decorationRejection(kind, at: tile) {
            case let .site(reason): return .turnedDown(reason, placing: item, at: tile, in: world)
            case .needsSoil: return .needsSoil(kind)
            case nil: break
            }
        }
        return world.economy.balance >= item.price ? nil : .noMoney
    }

    func placementRefusal(_ kind: BuildingKind, at tile: TileCoordinate) -> PlacementRefusal? {
        placementRefusal(.building(kind), at: tile)
    }

    /// Shows why `item` can't go on `tile` and returns true, or returns
    /// false when it can.
    func refusesPlacement(_ item: BuildItem, at tile: TileCoordinate) -> Bool {
        guard let refusal = placementRefusal(item, at: tile) else { return false }
        refuse(refusal)
        return true
    }

    /// The words, sound and haptic of a turned-down placement.
    func refuse(_ refusal: PlacementRefusal) {
        hud.showRejection(refusal.message(in: world), now: Date())
        UISounds.play(.reject)
        haptics.play(.refused)
    }

    /// Queues a placement and taps the haptic, unless the same one is
    /// already waiting for the tick: it could only be rejected there.
    func enqueuePlacement(_ item: BuildItem, at tile: TileCoordinate) {
        let command: Command = switch item {
        case let .building(kind): .place(kind, at: tile)
        case let .decoration(kind): .decorate(kind, at: [tile])
        }
        if case .decoration = item { return placePieces(command) }
        place(command)
    }

    /// A `decorate` command, for one piece or a row of them: one step for Undo.
    func placePieces(_ command: Command) {
        if place(command) { UISounds.play(.place) }
    }

    @discardableResult
    private func place(_ command: Command) -> Bool {
        guard !world.pendingCommands.contains(command) else { return false }
        beginUndoStep()
        enqueue(command)
        haptics.play(.placed)
        return true
    }

    func costBreakdown(
        for kind: BuildingKind,
        anchor: TileCoordinate
    ) -> [Good: GhostCost]? {
        let cost = world.materialCost(of: kind, for: .player)
        guard !cost.isEmpty else { return nil }
        let tileToIsland = world.tileToIslandMap()
        let islandID = world.islandID(for: kind, at: anchor, tileToIsland: tileToIsland)
        let available = world.islandStockpile(on: islandID, tileToIsland: tileToIsland)
        var breakdown: [Good: GhostCost] = [:]
        for (good, need) in cost {
            let have = available[good] ?? 0
            let status = statusFor(
                need: need, have: have,
                good: good, islandID: islandID,
                tileToIsland: tileToIsland
            )
            breakdown[good] = GhostCost(need: need, have: have, status: status)
        }
        return breakdown
    }

    private func statusFor(
        need: Int,
        have: Int,
        good: Good,
        islandID: IslandID?,
        tileToIsland: [TileCoordinate: IslandID]
    ) -> CostStatus {
        if have >= need { return .ok }
        guard let islandID else { return .blocked }
        let supplied = world.producesGood(
            onIsland: islandID, good: good, tileToIsland: tileToIsland
        )
        return supplied ? .queueable : .blocked
    }

    /// A placement the world would turn down: one of its rules, or a
    /// price above the balance.
    enum PlacementRefusal: Equatable {
        case rejected(PlacementRejection)
        case noMoney
        /// A building or a decoration stands on the site.
        case occupied(by: BuildItem)
        /// Paving lies where something grows.
        case needsSoil(DecorationKind)

        /// The world's `reason` against `item` at `anchor`, with what is in the way where there is something.
        static func turnedDown(
            _ reason: PlacementRejection, placing item: BuildItem, at anchor: TileCoordinate, in world: World
        ) -> PlacementRefusal {
            guard reason == .tileOccupied else { return .rejected(reason) }
            let blocker = item.footprint.tiles(anchor: anchor).lazy.compactMap { tile -> BuildItem? in
                if let building = world.occupiedTiles[tile].flatMap({ world.buildings[$0] }) { return .building(building.kind) }
                return world.decorations?.topPiece(at: tile).map { .decoration($0.kind) }
            }.first
            return blocker.map { .occupied(by: $0) } ?? .rejected(reason)
        }

        func message(in world: World) -> String {
            switch self {
            case let .rejected(reason): PlacementRejectionText.message(for: reason, in: world)
            case .noMoney: GameText.string("placement.noMoney")
            case let .occupied(item): GameText.string("placement.occupiedBy", item.displayName)
            case let .needsSoil(kind): GameText.string("placement.needsSoil.\(kind.rawValue)")
            }
        }
    }

    public struct GhostPreview: Equatable, Sendable {
        public let item: BuildItem
        public let tile: TileCoordinate
        public let valid: Bool
        /// Per-good `(need, have)` pair for the armed building on the
        /// hovered island. Nil when the building is free of materials
        /// (road, town center) — the cost row hides entirely. The view
        /// renders a chip per entry; goods where `have < need` paint
        /// red.
        public let costBreakdown: [Good: GhostCost]?

        /// The tiles of a row being dragged, the first of them `tile`; empty otherwise.
        public let row: [TileCoordinate]

        /// The building; nil for a decoration.
        public var kind: BuildingKind? {
            item.building
        }

        public init(
            item: BuildItem,
            tile: TileCoordinate,
            valid: Bool,
            costBreakdown: [Good: GhostCost]? = nil,
            row: [TileCoordinate] = []
        ) {
            self.item = item
            self.tile = tile
            self.valid = valid
            self.costBreakdown = costBreakdown
            self.row = row
        }

        /// View-helper: `isShort(.wood, in: breakdown)` returns true
        /// when the chip should render in the destructive style.
        public static func isShort(_ good: Good, in breakdown: [Good: GhostCost]) -> Bool {
            (breakdown[good]?.isShort) ?? false
        }
    }
}
