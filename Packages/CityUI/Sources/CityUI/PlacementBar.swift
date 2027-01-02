import CityCore
import Foundation

/// What the iPhone's placement bar shows for the pending building. Spec:
/// `platform-shells` / Placement bar on iPhone.
struct PlacementBarContent: Equatable {
    struct Material: Equatable, Identifiable {
        let good: Good
        /// "4 planks", "2", or "4 of 6" while the island holds too little.
        let text: String
        /// For a narrow bar: "4", "2" or "4/6".
        let compactText: String
        let isShort: Bool
        /// What the building will wait for, as "4 planks"; nil unless it may be placed while short.
        var waited: String?
        /// The amounts in words, for VoiceOver.
        let spoken: String

        var id: Good {
            good
        }

        var isWaited: Bool {
            waited != nil
        }
    }

    let item: BuildItem
    let name: String
    let price: String
    let materials: [Material]
    /// Why the check would not build here; nil when it would.
    let reason: String?
    /// A warning line on top of the bar about the road.
    var roadLine: String?
    /// A line on top of a view that opened by itself.
    var nextLine: String?
    /// A second line, such as where a missing road leads. It wraps, and the bar grows with it.
    var note: String?
    /// Whether the picture opens the tray.
    var offersOthers = true
    /// What the check is called.
    var confirmKey = "touch.place"
    /// The check is off with nothing to name as the reason.
    var refusesConfirm = false
    /// Read instead of the name, price and materials.
    var spoken: String?
    /// The town's, for the picture of a decoration.
    var culture: Culture = .northernEuropean

    var canConfirm: Bool {
        reason == nil && !refusesConfirm
    }

    /// Before the tap: the building can start, and what it will wait for.
    var waitLine: String? {
        let waited = materials.compactMap(\.waited)
        return waited.isEmpty ? nil : Self.waitLine(waited)
    }

    var spokenSummary: String {
        spoken ?? ([name, price] + materials.map(\.spoken) + [roadLine].compactMap(\.self)).joined(separator: ", ")
    }

    static func waitLine(_ amounts: [String]) -> String {
        GameText.string("placement.bar.waits", amounts.joined(separator: ", "))
    }

    /// `canStart` is false when the placement is refused; a short good is then not waited for.
    @MainActor
    static func materials(_ breakdown: [Good: GhostCost], canStart: Bool = false) -> [Material] {
        Good.allCases.compactMap { good in
            guard let cost = breakdown[good] else { return nil }
            let need = GameText.number(cost.need)
            let text = if cost.isShort {
                GameText.string("placement.bar.have", cost.have, cost.need)
            } else if breakdown.count == 1 {
                "\(need) \(GameText.inSentence(good.name(counting: cost.need)))"
            } else {
                need
            }
            return Material(
                good: good, text: text, compactText: cost.isShort ? "\(GameText.number(cost.have))/\(need)" : need,
                isShort: cost.isShort,
                waited: canStart && cost.isShort ? PortHomeSection.amount(cost.need - cost.have, good) : nil,
                spoken: ToolStripView.label(for: good, cost: cost, canStart: canStart)
            )
        }
    }
}

/// The bar's two swaps, onto and off the screen, and the taps it ignores
/// right after one: a second tap on the check would otherwise hit whatever
/// took its place.
enum BarSwapGuard {
    static let duration: TimeInterval = 0.35

    static func accepts(tapAt now: Date, swappedAt: Date?) -> Bool {
        guard let swappedAt else { return true }
        return now.timeIntervalSince(swappedAt) >= duration
    }
}

extension GameSession {
    /// The bar's content; nil unless a placement is pending.
    var placementBar: PlacementBarContent? {
        guard let pending = pendingPlacement else { return roadGapBar }
        let refusal = placementRefusal(pending.item, at: pending.anchor)
        let breakdown = pending.kind.flatMap { costBreakdown(for: $0, anchor: pending.anchor) } ?? [:]
        return PlacementBarContent(
            item: pending.item,
            name: pending.item.displayName,
            price: HUDViewModel.formatMoney(pending.item.price, locale: Language.current.locale),
            materials: PlacementBarContent.materials(breakdown, canStart: refusal == nil),
            reason: refusal?.message(in: world),
            roadLine: refusal == nil ? pending.kind.flatMap { roadLine(for: $0, at: pending.anchor) } : nil,
            culture: world.culture
        )
    }

    /// The bar's check, ignored right after the bars swap. With `showsFirst`,
    /// a building the player cannot see is shown instead of built.
    func confirmFromPlacementBar(now: Date = Date(), showsFirst: Bool = true, animated: Bool = false) {
        guard BarSwapGuard.accepts(tapAt: now, swappedAt: hud.barsSwappedAt) else { return }
        // At the map's limit there is nothing more to show, and the check builds.
        if showsFirst, isPlotHidden, bringPlotIntoView(animated: animated) { return }
        confirmPendingPlacement()
        clearRefusalWithItsGhost()
    }

    /// The bar's cross, ignored right after the bars swap.
    func cancelFromPlacementBar(now: Date = Date()) {
        guard BarSwapGuard.accepts(tapAt: now, swappedAt: hud.barsSwappedAt) else { return }
        cancelPendingPlacement()
        clearRefusalWithItsGhost()
    }

    /// Records that the build bar and the placement bar changed places.
    func noteBarSwap(wasUp: Bool) {
        if wasUp != showsPendingBar {
            let now = Date()
            hud.noteSwap(at: now)
            if showsPendingBar {
                // The bar is back, and its own buttons must work.
                hud.spotShield = BarSpotShield()
            } else if !isPlacementPending, let screen = hud.placementScreen {
                // Only the iPhone's bar records a screen. Its buttons are shielded once the
                // building is gone, not while the tray stands in for them.
                hud.spotShield.cover(PlacementBarLayout.buttonFrames(on: screen), at: now)
            }
        }
        if !isPlacementPending { hud.placementScreen = nil }
    }

    private func clearRefusalWithItsGhost() {
        if !isPlacementPending { hud.clearRejection() }
    }
}
