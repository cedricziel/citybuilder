import CityCore
import SwiftUI

/// The placement step the player can still take back, as the shell shows it.
/// Spec: `platform-shells` / Undo after placing.
struct UndoPill: Equatable {
    let step: UInt32
    let item: BuildItem
    /// The road tiles, or the pieces of a row.
    let tiles: Int
    let refund: Int64
    /// Undo was asked for while the game stands still.
    let isWaiting: Bool

    var kind: BuildingKind? {
        item.building
    }

    var title: String {
        if isWaiting { return GameText.string("undo.waiting", item.displayName) }
        guard tiles > 1, item.building != nil else { return shortTitle }
        let count = GameText.string("count.tile", tiles)
        return GameText.string("undo.built.many", item.displayName, count, HUDViewModel.formatMoney(refund))
    }

    /// For a narrow pill: without the tile count.
    var shortTitle: String {
        if isWaiting { return GameText.string("undo.waiting.short") }
        let money = HUDViewModel.formatMoney(refund)
        if case let .decoration(kind) = item {
            return "\(GameText.string("undo.decor.\(kind.rawValue)", tiles)) · \(money)"
        }
        // A road stands at once; a building may still wait for its materials.
        if kind == .road { return GameText.string("undo.built", item.displayName, money) }
        return GameText.string("undo.placed", item.displayName, money)
    }
}

/// What the shell keeps to show the offer; the offer itself is the world's.
struct UndoClock {
    /// Ten seconds of play, in firings of the 10 Hz timer.
    static let firings = 100

    var step: UInt32?
    var tiles = 0
    var firingsLeft = 0
    var isDragging = false
    var announced: UndoPill?
    var manager: UndoManager?
    var announce: @MainActor (String) -> Void = { AccessibilityNotification.Announcement($0).post() }
}

extension GameSession {
    /// Something on screen can offer an undo: the pill on iPhone and iPad, the
    /// Mac's Edit menu, or Apple TV's held select.
    private var offersUndo: Bool {
        showsUndoPill || showsUndoHold || undoClock.manager != nil
    }

    private var showsUndoPill: Bool {
        undoIdiom?.isTouch == true
    }

    private var showsUndoHold: Bool {
        undoIdiom == .tv
    }

    /// Nothing ticks, so a queued command waits.
    var isStandingStill: Bool {
        isPaused || holdsForCard || chapterCard != nil || holdsForOrders
    }

    /// The pill to draw now: it gives way to whatever else needs its place. On
    /// iPhone that is also the First steps card, the stocks and the callout.
    var visibleUndoPill: UndoPill? {
        guard showsUndoPill, !isPlacementPending, demolishRequest == nil, tileMenuRequest == nil,
              !isOrdersPresented
        else { return nil }
        if showsPhonePanels, hud.isFirstStepsExpanded || phonePanel == .stocks || phonePanel == .callout {
            return nil
        }
        return undoPill
    }

    /// Apple TV's label: the offer, while a tool is armed and holding select
    /// would take it back. In inspect mode the hold opens the tile menu, and
    /// while a road is painted it does nothing.
    var undoHoldOffer: UndoPill? {
        guard showsUndoHold, selectedTool != .inspect, !isPaintingRoad, routeAuthoring == nil,
              overview == nil, demolishRequest == nil, tileMenuRequest == nil, !isOrdersPresented
        else { return nil }
        return undoPill
    }

    /// Marks the player's next placements as one step.
    func beginUndoStep() {
        if offersUndo, !undoClock.isDragging { enqueue(.beginUndoStep) }
    }

    /// The first tile of a drag, or of a road painted with the Apple TV
    /// remote, begins the step the whole stretch belongs to.
    func beginDragUndoStep() {
        guard !undoClock.isDragging else { return }
        beginUndoStep()
        undoClock.isDragging = true
    }

    func endDragUndoStep() {
        undoClock.isDragging = false
        refreshUndoPill()
    }

    /// A road painted with the Apple TV remote is one step, start to stop.
    func paintingRoadChanged(from wasPainting: Bool) {
        guard isPaintingRoad != wasPainting else { return }
        if isPaintingRoad { beginDragUndoStep() } else { endDragUndoStep() }
    }

    func undoLastPlacement() {
        guard let pill = undoPill, !pill.isWaiting else { return }
        UISounds.play(.tap)
        enqueue(.undoPlacement(step: pill.step))
    }

    /// Ten seconds of play; a game that stands still keeps the time.
    func advanceUndoClock() {
        guard !isStandingStill, undoClock.firingsLeft > 0 else { return }
        undoClock.firingsLeft -= 1
        if undoClock.firingsLeft == 0 { refreshUndoPill() }
    }

    /// Brings the pill, the Edit menu and VoiceOver up to the world's offer.
    func refreshUndoPill() {
        guard offersUndo else { return }
        let (offer, isWaiting) = standingOffer()
        let count = offer.map { $0.row?.anchors.count ?? $0.placements.count } ?? 0
        if let offer, offer.step != undoClock.step || count != undoClock.tiles {
            undoClock.step = offer.step
            undoClock.tiles = count
            undoClock.firingsLeft = UndoClock.firings
        }
        let pill: UndoPill? = offer.flatMap { offer in
            let item = offer.row.map { BuildItem.decoration($0.kind) }
                ?? offer.placements.first.map { .building($0.kind) }
            guard undoClock.firingsLeft > 0, let item else { return nil }
            return UndoPill(
                step: offer.step, item: item, tiles: count,
                refund: offer.refund, isWaiting: isWaiting
            )
        }
        if pill != undoPill {
            undoPill = pill
            registerUndo()
        }
        announceUndoPill()
    }

    /// The Mac's undo manager, so that Edit > Undo and ⌘Z take a placement
    /// back and a text field keeps its own undo.
    func bindUndo(_ manager: UndoManager?) {
        undoClock.manager?.removeAllActions(withTarget: self)
        undoClock.manager = manager
        registerUndo()
        refreshUndoPill()
    }

    /// The world's offer and whether its undo already waits in the queue. A
    /// placement or demolish queued in a still game will replace the offer.
    private func standingOffer() -> (UndoOffer?, isWaiting: Bool) {
        guard let offer = world.undoOffer, isStandingStill else { return (world.undoOffer, false) }
        for command in world.pendingCommands {
            switch command {
            case .undoPlacement(offer.step): return (offer, true)
            case .place, .demolish, .decorate, .clearDecorations: return (nil, false)
            default: continue
            }
        }
        return (offer, false)
    }

    private func registerUndo() {
        // Taking the undo is what changes the pill; the manager drops it itself.
        guard let manager = undoClock.manager, !manager.isUndoing else { return }
        manager.removeAllActions(withTarget: self)
        guard let pill = undoPill, !pill.isWaiting else { return }
        // A group of its own: the offer may come from the game's timer, where
        // AppKit's per-event group stays open until the next input, and Edit >
        // Undo with it, even after the offer has ended.
        let byEvent = manager.groupsByEvent
        if manager.groupingLevel == 0 { manager.groupsByEvent = false }
        manager.beginUndoGrouping()
        manager.registerUndo(withTarget: self) { session in
            MainActor.assumeIsolated { session.undoLastPlacement() }
        }
        manager.setActionName(pill.item.displayName)
        manager.endUndoGrouping()
        manager.groupsByEvent = byEvent
    }

    /// Once per step, when a road swipe has ended, and once more when its
    /// undo starts to wait.
    private func announceUndoPill() {
        let held = undoHoldOffer
        guard let pill = visibleUndoPill ?? held, !undoClock.isDragging,
              pill.step != undoClock.announced?.step || pill.isWaiting != undoClock.announced?.isWaiting,
              !world.pendingCommands.contains(where: \.isPlacement)
        else { return }
        undoClock.announced = pill
        undoClock.announce(held == nil || pill.isWaiting ? pill.title : "\(pill.title). \(GameText.string("undo.holdHint"))")
    }
}

private extension Command {
    /// Whether the offer is about to change with what it places.
    var isPlacement: Bool {
        switch self {
        case .place, .decorate: true
        default: false
        }
    }
}
