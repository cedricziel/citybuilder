import CityCore
import Foundation

/// The four iso-grid axes the placement HUD nudges along. CityUI mirrors
/// CityRender2D's `IsoDirection` rather than importing it, so the UI
/// package keeps no dependency on the renderer (see
/// `SnapshotRendererRegistry`). Spec: `rendering-2_5d` / Iso direction
/// enumeration, Placement HUD.
public enum NudgeDirection: Hashable, Sendable, CaseIterable {
    case ne, se, sw, nw

    /// Tile-grid step for one nudge; same table as `IsoDirection`.
    public var tileOffset: (dx: Int, dy: Int) {
        switch self {
        case .ne: (dx: 0, dy: -1)
        case .se: (dx: 1, dy: 0)
        case .sw: (dx: 0, dy: 1)
        case .nw: (dx: -1, dy: 0)
        }
    }

    /// What VoiceOver calls this direction's arrow.
    var spokenLabel: String {
        switch self {
        case .ne: GameText.string("a11y.move.northEast")
        case .se: GameText.string("a11y.move.southEast")
        case .sw: GameText.string("a11y.move.southWest")
        case .nw: GameText.string("a11y.move.northWest")
        }
    }
}

/// A building the player is still positioning. Session-local: it is
/// never saved and never reaches the world's command queue until the
/// player confirms. Spec: `rendering-2_5d` / Placement-confirmation intents.
public struct PendingPlacement: Equatable, Sendable {
    public let item: BuildItem
    public var anchor: TileCoordinate
    /// Tile the placement started on.
    public let origin: TileCoordinate

    /// The building waiting; nil while it is a decoration.
    public var kind: BuildingKind? {
        item.building
    }

    public init(kind: BuildingKind, anchor: TileCoordinate, origin: TileCoordinate) {
        self.init(item: .building(kind), anchor: anchor, origin: origin)
    }

    public init(item: BuildItem, anchor: TileCoordinate, origin: TileCoordinate) {
        self.item = item
        self.anchor = anchor
        self.origin = origin
    }
}

extension GameSession {
    /// Buildings other than roads wait for a confirmation on iOS; roads
    /// and demolition keep painting tile by tile.
    func needsConfirmation(_ kind: BuildingKind) -> Bool {
        confirmsBuildingPlacement && kind != .road
    }

    /// Of the decorations only the two dear ones wait; the others stand at the tap, like a road.
    func needsConfirmation(_ kind: DecorationKind) -> Bool {
        confirmsBuildingPlacement && kind.isDear
    }
}

public extension GameSession {
    /// A drag pans the camera unless the armed tool paints tile by tile.
    /// Nothing paints while a placement is pending, whatever is armed, so
    /// the player can still move the view while positioning it.
    var allowsCameraPan: Bool {
        if isPlacementPending { return true }
        return switch selectedTool {
        case .inspect: true
        case let .place(kind): needsConfirmation(kind)
        case .demolish: false
        // A drag draws a row. The dear two have none, so theirs moves the map.
        case let .decorate(kind): kind.isDear
        }
    }

    /// `-uiTestPlace` arms a building with its ghost on a tile, pending
    /// where placement waits for a confirmation; `-uiTestSelect` selects a
    /// tile. A tile off the map is ignored. Debug launches only.
    internal func applyTestTool(fromArguments arguments: [String]) {
        if let (kind, tile) = UITestSeed.placement(fromArguments: arguments), world.contains(tile) {
            selectTool(.place(kind))
            if needsConfirmation(kind) {
                beginPendingPlacement(kind: kind, at: tile)
            } else {
                hoveredTile = tile
            }
        } else if let tile = UITestSeed.selection(fromArguments: arguments), world.contains(tile) {
            selectTool(.inspect)
            selectedTile = tile
        }
    }

    /// Whether a building or a road gap waits with its bar up, rather than the tray over it.
    var showsPendingBar: Bool {
        isPlacementPending && !isChoosingBuilding
    }

    /// The bar's picture: the tray takes the bar's place, and the ghost stays.
    internal func chooseBuilding() {
        guard pendingPlacement != nil else { return }
        isChoosingBuilding = true
        noteBarSwap(wasUp: true)
    }

    /// Back to the bar, with the ghost as it was.
    internal func keepPendingBuilding() {
        guard isChoosingBuilding else { return }
        isChoosingBuilding = false
        noteBarSwap(wasUp: false)
        hud.swapShieldsScreen = true
    }

    /// Arms `item` and puts its ghost where the waiting one stood. One that needs no confirmation
    /// drops the ghost and stays armed for the next tap.
    internal func changePendingBuilding(to item: BuildItem) {
        guard let pending = pendingPlacement, !isGameOver else { return }
        let screen = hud.placementScreen
        // Arming a tool drops the ghost, so it is set first. Arming the armed one would disarm it.
        if selectedTool != item.tool { selectTool(item.tool) }
        if case let .decoration(kind) = item, !needsConfirmation(kind) {
            cancelPendingPlacement()
            keepPendingBuilding()
            return
        }
        pendingPlacement = PendingPlacement(item: item, anchor: pending.anchor, origin: pending.origin)
        keepPendingBuilding()
        // Still the same screen: a turn while choosing must still be noticed.
        hud.placementScreen = screen
        hud.swapShieldsScreen = true
    }

    func beginPendingPlacement(kind: BuildingKind, at tile: TileCoordinate) {
        beginPendingPlacement(.building(kind), at: tile)
    }

    func beginPendingPlacement(_ item: BuildItem, at tile: TileCoordinate) {
        guard !isGameOver else { return }
        pendingRoadGap = nil
        pendingPlacement = PendingPlacement(item: item, anchor: tile, origin: tile)
    }

    /// Moves the anchor one tile along `direction`; a step off the map
    /// does nothing.
    func nudgePendingPlacement(_ direction: NudgeDirection) {
        guard let anchor = pendingPlacement?.anchor else { return }
        let offset = direction.tileOffset
        movePendingPlacement(to: TileCoordinate(x: anchor.x + offset.dx, y: anchor.y + offset.dy))
    }

    /// Moves the ghost to `tile` without building; a tile off the map does
    /// nothing. A refused tile keeps the ghost, and the HUD says why.
    internal func movePendingPlacement(to tile: TileCoordinate) {
        guard world.contains(tile) else { return }
        pendingPlacement?.anchor = tile
    }

    /// Enqueues the placement and clears the pending state. A placement
    /// the world would reject stays pending, with the reason on the HUD,
    /// so the player can nudge it somewhere valid.
    func confirmPendingPlacement() {
        if pendingRoadGap != nil { return confirmRoadGap() }
        guard let pending = pendingPlacement, !refusesPlacement(pending.item, at: pending.anchor) else { return }
        enqueuePlacement(pending.item, at: pending.anchor)
        pendingPlacement = nil
        // On wide screens one click places the next building at once, so nothing opens there.
        if showsPhonePanels, let kind = pending.kind { roadOffer.site = (kind, pending.anchor) }
    }

    func cancelPendingPlacement() {
        if pendingRoadGap?.isOffered == true { roadOffer.isRefused = true }
        pendingPlacement = nil
        pendingRoadGap = nil
    }
}
