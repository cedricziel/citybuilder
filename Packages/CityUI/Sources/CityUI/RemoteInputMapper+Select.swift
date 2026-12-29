import CityCore
import Foundation

/// Select, hold, the reticle tooltip and building placement. Spec:
/// `tv-remote-controls` / Select and hold on the map, Reticle tooltip,
/// Placement follows the reticle. Design D5.
extension RemoteInputMapper {
    /// The building whose tooltip shows beside the reticle: the inspect
    /// tool rested on it for the hover delay, with no placement pending.
    public func tooltipBuilding(at time: TimeInterval, session: GameSession) -> EntityID? {
        guard let id = Self.tooltipTarget(in: session),
              tooltip.currentTarget == Self.tooltipKey(id),
              tooltip.shouldShowTooltip(at: time)
        else { return nil }
        return id
    }

    /// Choosing a building in the rail or the tile menu moves focus to the
    /// map and starts its placement at the reticle; the road arms the
    /// road tool instead.
    public mutating func chooseBuilding(_ kind: BuildingKind, at _: TimeInterval, session: GameSession) -> [RemoteEffect] {
        if session.selectedTool != .place(kind) {
            session.selectTool(.place(kind))
        }
        guard session.selectedTool == .place(kind) else { return [] }
        session.tileMenuRequest = nil
        if kind != .road {
            session.beginPendingPlacement(kind: kind, at: session.reticleTile)
        }
        focus = .map
        return [.focusMap]
    }

    /// A decoration from the rail moves focus to the map. The statue and the fountain start their
    /// placement at the reticle, as a building does; the others stay picked for select.
    mutating func chooseDecoration(_ kind: DecorationKind, session: GameSession) -> [RemoteEffect] {
        if session.selectedTool != .decorate(kind) {
            session.selectTool(.decorate(kind))
        }
        guard session.selectedTool == .decorate(kind) else { return [] }
        session.tileMenuRequest = nil
        if kind.isDear {
            session.beginPendingPlacement(.decoration(kind), at: session.reticleTile)
        }
        focus = .map
        return [.focusMap]
    }

    mutating func updateTooltip(at time: TimeInterval, session: GameSession) {
        tooltip.hoverChanged(to: Self.tooltipTarget(in: session).map(Self.tooltipKey), at: time)
    }

    /// Forgets the held select, without a tap.
    mutating func releaseSelect() {
        selectDownAt = nil
        undoHoldStep = nil
    }

    /// A select held past the hold duration is no longer a tap. It opens the
    /// tile menu when the inspect tool is active, no placement is pending and
    /// the game is not in route mode, and takes the last placement back when
    /// held on with a tool armed. Otherwise it does nothing.
    mutating func holdSelectIfDue(at time: TimeInterval, session: GameSession) {
        holdUndoIfDue(at: time, session: session)
        guard let downAt = selectDownAt, !selectHoldFired, time - downAt >= Self.holdDuration else { return }
        selectHoldFired = true
        if session.selectedTool == .inspect, session.pendingPlacement == nil, session.routeAuthoring == nil {
            session.handleLongPress(at: session.reticleTile)
        }
    }

    private mutating func holdUndoIfDue(at time: TimeInterval, session: GameSession) {
        guard let downAt = selectDownAt, let step = undoHoldStep, time - downAt >= Self.undoHoldDuration else { return }
        undoHoldStep = nil
        if session.undoHoldOffer?.step == step { session.undoLastPlacement() }
    }

    mutating func selectReleased(at time: TimeInterval, session: GameSession) -> [RemoteEffect] {
        holdSelectIfDue(at: time, session: session)
        defer { releaseSelect() }
        guard selectDownAt != nil, !selectHoldFired else { return [] }
        return tap(session: session)
    }

    /// A short select acts as a tap on the reticle tile, confirms a
    /// pending placement, or focuses the callout of the building that is
    /// already selected.
    private mutating func tap(session: GameSession) -> [RemoteEffect] {
        let reticle = session.reticleTile
        if session.pendingRoadGap != nil {
            session.confirmPendingPlacement()
            return []
        }
        if let pending = session.pendingPlacement {
            session.confirmPendingPlacement()
            if session.pendingPlacement == nil {
                session.beginPendingPlacement(pending.item, at: reticle)
            }
            return []
        }
        let reselects = session.routeAuthoring == nil && session.selectedTool == .inspect
            && session.selectedTile == reticle && session.world.occupiedTiles[reticle] != nil
        if reselects {
            focus = .hud
            return [.focusInspector]
        }
        if session.selectedTool == .place(.road), session.routeAuthoring == nil {
            toggleRoadPainting(session: session)
            return []
        }
        if case let .decorate(kind) = session.selectedTool, !kind.isDear, session.routeAuthoring == nil {
            return selectRow(session: session)
        }
        session.handleTap(at: reticle)
        // The demolish confirmation takes the remote until it closes.
        guard session.demolishRequest != nil else { return [] }
        focus = .hud
        return [.focusHUD]
    }

    private static func tooltipTarget(in session: GameSession) -> EntityID? {
        guard session.selectedTool == .inspect, session.pendingPlacement == nil, session.routeAuthoring == nil
        else { return nil }
        return session.world.occupiedTiles[session.reticleTile]
    }

    private static func tooltipKey(_ id: EntityID) -> String {
        String(id.raw)
    }
}
