import CityCore
import SwiftUI

/// The placement step the player can still take back, as the shell shows it.
/// Spec: `platform-shells` / Undo after placing.
struct UndoPill: Equatable {
    let step: UInt32
    let kind: BuildingKind
    let tiles: Int
    let refund: Int64
    /// Undo was asked for while the game stands still.
    let isWaiting: Bool

    var title: String {
        if isWaiting { return GameText.string("undo.waiting", kind.displayName) }
        guard tiles > 1 else { return shortTitle }
        let count = GameText.string("count.tile", tiles)
        return GameText.string("undo.built.many", kind.displayName, count, HUDViewModel.formatMoney(refund))
    }

    /// For a narrow pill: without the tile count.
    var shortTitle: String {
        if isWaiting { return GameText.string("undo.waiting.short") }
        return GameText.string("undo.built", kind.displayName, HUDViewModel.formatMoney(refund))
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
    /// Something on screen can offer an undo: the pill on iPhone and iPad, or
    /// the Mac's Edit menu.
    private var offersUndo: Bool {
        showsUndoPill || undoClock.manager != nil
    }

    /// Nothing ticks, so a queued command waits.
    var isStandingStill: Bool {
        isPaused || holdsForCard || chapterCard != nil
    }

    /// The pill to draw now: it gives way to whatever else needs its place. On
    /// iPhone that is also the First steps card, the stocks and the callout.
    var visibleUndoPill: UndoPill? {
        guard showsUndoPill, pendingPlacement == nil, demolishRequest == nil, tileMenuRequest == nil,
              !isOrdersPresented
        else { return nil }
        if showsPhonePanels, hud.isFirstStepsExpanded || phonePanel == .stocks || phonePanel == .callout {
            return nil
        }
        return undoPill
    }

    /// Whether the landscape row keeps a place for the pill beside the tool strip,
    /// shown or not: the strip is up and a placement can offer an undo.
    var reservesUndoSlot: Bool {
        showsUndoPill && selectedTool != .inspect && phonePanel != .stocks && BuildTrayLayout.showsToolStrip(
            drawerOpen: buildRail.openDrawer != nil, isPhone: showsPhonePanels, showsGuide: firstStepsGuide != nil
        )
    }

    /// Marks the player's next placements as one step.
    func beginUndoStep() {
        if offersUndo { enqueue(.beginUndoStep) }
    }

    /// The first tile of a drag begins the step the whole drag belongs to.
    func beginDragUndoStep() {
        guard !undoClock.isDragging else { return }
        undoClock.isDragging = true
        beginUndoStep()
    }

    func endDragUndoStep() {
        undoClock.isDragging = false
        refreshUndoPill()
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
        if let offer, offer.step != undoClock.step || offer.placements.count != undoClock.tiles {
            undoClock.step = offer.step
            undoClock.tiles = offer.placements.count
            undoClock.firingsLeft = UndoClock.firings
        }
        let pill: UndoPill? = offer.flatMap { offer in
            guard undoClock.firingsLeft > 0, let kind = offer.placements.first?.kind else { return nil }
            return UndoPill(
                step: offer.step, kind: kind, tiles: offer.placements.count,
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
            case .place, .demolish: return (nil, false)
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
        manager.setActionName(pill.kind.displayName)
        manager.endUndoGrouping()
        manager.groupsByEvent = byEvent
    }

    /// Once per step, when a road swipe has ended, and once more when its
    /// undo starts to wait.
    private func announceUndoPill() {
        guard let pill = visibleUndoPill, !undoClock.isDragging,
              pill.step != undoClock.announced?.step || pill.isWaiting != undoClock.announced?.isWaiting,
              !world.pendingCommands.contains(where: { if case .place = $0 { true } else { false } })
        else { return }
        undoClock.announced = pill
        undoClock.announce(pill.title)
    }
}
