import CityCore
import Foundation

extension GameSession {
    /// Ghost preview state derived from the armed tool + hovered tile.
    /// `valid` runs the same canPlace check the simulation will use at
    /// the tick boundary, so the green / red tint matches reality.
    /// A pending placement overrides the hover.
    public func ghostState() -> GhostPreview? {
        ghostSite().map { ghostPreview(kind: $0.kind, tile: $0.tile) }
    }

    /// The building and tile the ghost shows: the pending placement, else
    /// the armed building at the hovered tile.
    func ghostSite() -> (kind: BuildingKind, tile: TileCoordinate)? {
        if let pending = pendingPlacement { return (pending.kind, pending.anchor) }
        guard let tile = hoveredTile, case let .place(kind) = selectedTool else { return nil }
        return (kind, tile)
    }

    private func ghostPreview(kind: BuildingKind, tile: TileCoordinate) -> GhostPreview {
        GhostPreview(
            kind: kind, tile: tile, valid: isValidPlacement(kind, at: tile),
            costBreakdown: costBreakdown(for: kind, anchor: tile)
        )
    }

    /// Whether the player may place `kind` at `tile` and can pay for it,
    /// the ghost's green tint.
    func isValidPlacement(_ kind: BuildingKind, at tile: TileCoordinate) -> Bool {
        placementRefusal(kind, at: tile) == nil
    }

    /// Why the world would turn down `kind` at `tile` right now, nil when
    /// it would build it. Covers the money the simulation charges too.
    func placementRefusal(_ kind: BuildingKind, at tile: TileCoordinate) -> PlacementRefusal? {
        if case let .rejected(reason) = world.canPlace(kind, at: tile) {
            return .turnedDown(reason, placing: kind, at: tile, in: world)
        }
        return world.economy.balance >= BuildingCatalog.spec(for: kind).cost ? nil : .noMoney
    }

    /// Shows why `kind` can't go on `tile` and returns true, or returns
    /// false when it can.
    func refusesPlacement(_ kind: BuildingKind, at tile: TileCoordinate) -> Bool {
        guard let refusal = placementRefusal(kind, at: tile) else { return false }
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
    func enqueuePlacement(_ kind: BuildingKind, at tile: TileCoordinate) {
        let command = Command.place(kind, at: tile)
        guard !world.pendingCommands.contains(command) else { return }
        beginUndoStep()
        enqueue(command)
        haptics.play(.placed)
    }

    /// The island the build tools price from: the one under the middle of the view. Over water or a
    /// rival's island, the one the status pill still names if the player has built there, else their nearest.
    var viewedIsland: IslandID? {
        let view = viewedTile
        let tileToIsland = world.tileToIslandMap()
        if let island = drawable(tileToIsland[view]) { return island }
        let theirs = world.buildings.values.filter { $0.owner == .player }.compactMap { building in
            world.islandFor(building: building, tileToIsland: tileToIsland).map { (island: $0, building: building) }
        }
        if let shown = hud.currentIsland?.id, theirs.contains(where: { $0.island == shown }) { return shown }
        func reach(_ building: Building) -> (Int, UInt32) {
            (abs(building.anchor.x - view.x) + abs(building.anchor.y - view.y), building.id.raw)
        }
        return theirs.min { reach($0.building) < reach($1.building) }?.island
    }

    func costBreakdown(
        for kind: BuildingKind,
        anchor: TileCoordinate
    ) -> [Good: GhostCost]? {
        // A site over open water or on a rival's island has no stock of the player's own.
        let site = world.islandID(for: kind, at: anchor, tileToIsland: world.tileToIslandMap())
        return costBreakdown(for: kind, on: drawable(site) ?? viewedIsland)
    }

    /// Nil for a rival's island: the player draws nothing from their stores.
    private func drawable(_ island: IslandID?) -> IslandID? {
        island.flatMap { world.owner(ofIsland: $0)?.rivalID == nil ? $0 : nil }
    }

    func costBreakdown(for kind: BuildingKind, on islandID: IslandID?) -> [Good: GhostCost]? {
        let cost = world.materialCost(of: kind, for: .player)
        guard !cost.isEmpty else { return nil }
        let tileToIsland = world.tileToIslandMap()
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
        /// A building stands on the site.
        case occupied(by: BuildingKind)

        /// The world's `reason` against `kind` at `anchor`, with the building in the way where there is one.
        static func turnedDown(
            _ reason: PlacementRejection, placing kind: BuildingKind, at anchor: TileCoordinate, in world: World
        ) -> PlacementRefusal {
            guard reason == .tileOccupied else { return .rejected(reason) }
            let blocker = BuildingCatalog.spec(for: kind).footprint.tiles(anchor: anchor).lazy
                .compactMap { world.occupiedTiles[$0].flatMap { world.buildings[$0] } }.first
            return blocker.map { .occupied(by: $0.kind) } ?? .rejected(reason)
        }

        func message(in world: World) -> String {
            switch self {
            case let .rejected(reason): PlacementRejectionText.message(for: reason, in: world)
            case .noMoney: GameText.string("placement.noMoney")
            case let .occupied(kind): GameText.string("placement.occupiedBy", BuildTool.place(kind).displayName)
            }
        }
    }

    public struct GhostPreview: Equatable, Sendable {
        public let kind: BuildingKind
        public let tile: TileCoordinate
        public let valid: Bool
        /// Per-good `(need, have)` pair for the armed building on the
        /// hovered island. Nil when the building is free of materials
        /// (road, town center) — the cost row hides entirely. The view
        /// renders a chip per entry; goods where `have < need` paint
        /// red.
        public let costBreakdown: [Good: GhostCost]?

        public init(
            kind: BuildingKind,
            tile: TileCoordinate,
            valid: Bool,
            costBreakdown: [Good: GhostCost]? = nil
        ) {
            self.kind = kind
            self.tile = tile
            self.valid = valid
            self.costBreakdown = costBreakdown
        }

        /// View-helper: `isShort(.wood, in: breakdown)` returns true
        /// when the chip should render in the destructive style.
        public static func isShort(_ good: Good, in breakdown: [Good: GhostCost]) -> Bool {
            (breakdown[good]?.isShort) ?? false
        }
    }
}
