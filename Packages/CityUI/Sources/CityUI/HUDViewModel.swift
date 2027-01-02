import CityCore
import Foundation

/// View-model owned by CityUI and updated each snapshot. Pure data — no
/// SwiftUI imports here so headless tests can drive it.
@Observable
public final class HUDViewModel {
    public var money: Int64
    public var population: UInt64
    /// Island summary the HUD currently displays. Driven by the camera
    /// center: enters when the camera centers on an island; sticky over
    /// water (keeps the previous island until the camera reaches a new
    /// one); nil only when the camera has never been on any island.
    public var currentIsland: IslandSummary?
    /// The rival seated on `currentIsland`, nil on the player's islands.
    /// Spec: `platform-shells` / Rival islands and buildings in the UI.
    public var currentIslandRival: String?
    /// Season and year, such as "Spring 1200". Spec: `platform-shells` /
    /// HUD shows the date.
    public var dateText: String = ""
    /// SF Symbol for the time of day. Spec: `platform-shells` (city life).
    public var timeOfDaySymbol: String = "sun.max.fill"
    /// The seasonal event warned or under way. Spec: `platform-shells` /
    /// Seasonal events show banners and a chip.
    public var eventChip: EventChip?

    /// Whether the status pill's stocks tray is open. Spec:
    /// `platform-shells` / Status pill and stocks tray.
    public private(set) var isStocksTrayOpen = false {
        didSet {
            guard !isStocksTrayOpen else { return }
            showsAllGoods = false
            stocksPageGood = nil
            goodsInUse = []
        }
    }

    /// Whether the iPhone's stocks panel lists every good.
    var showsAllGoods = false
    /// The good whose page the panel shows.
    private(set) var stocksPageGood: Good?
    /// The goods someone on `currentIsland` needs or takes in, while the iPhone's panel is open.
    private(set) var goodsInUse: Set<Good> = []
    /// The stocks tray and the banners but the message one as laid out, in full-screen
    /// coordinates: the inspector callout stays clear of them.
    var panelFrames: [CGRect] = []
    /// The message banner, which an open callout lets draw over it rather than move.
    var messageBanner: SessionBannerFrame?
    /// The height of the dock and tool strip, or of the strip beside the
    /// rail: the placement buttons stay above it.
    var placementControlsHeight: CGFloat = 0
    /// The build controls' measured height, which the banners and the goal card clear.
    var bottomControlsHeight: CGFloat = 0
    /// Keeps the nudge arrows in place between quick taps.
    var arrowHold = ArrowHold()
    /// The iPhone's placement bar as laid out, zero until it is.
    var placementBarHeight: CGFloat = 0
    /// The screen the pending ghost was last placed on, to tell a turn of the phone.
    var placementScreen: HUDScreen?
    /// The tray just left the building: the whole screen swallows taps for a moment.
    var swapShieldsScreen = false
    var placementShowsMinimap = false
    /// When the build bar and the placement bar last changed places.
    var barsSwappedAt: Date?
    /// When the thumb bar last changed between its resting and building items.
    var thumbBarSwappedAt: Date?
    /// Where the placement bar's buttons were, while taps there are swallowed.
    var spotShield = BarSpotShield()
    /// Where the First steps card stood before a notice took it off.
    var guideShield = BarSpotShield()

    /// How long a placement rejection stays on screen.
    public static let rejectionDisplaySeconds: TimeInterval = 2.5

    private var rejection: (message: String, shownAt: Date)?
    /// Whether that message is no refusal.
    private(set) var rejectionIsNote = false

    public init(
        money: Int64 = 0,
        population: UInt64 = 0,
        currentIsland: IslandSummary? = nil
    ) {
        self.money = money
        self.population = population
        self.currentIsland = currentIsland
    }

    /// Apply a snapshot. Pure function from snapshot → HUD state.
    public func apply(_ snapshot: WorldSnapshot) {
        money = snapshot.economy.balance
        population = snapshot.totalPopulation
        dateText = GameText.date(snapshot.date)
        timeOfDaySymbol = Self.symbol(for: TimeOfDay(tick: snapshot.tickCount).phase)
        eventChip = snapshot.seasonalEvent.map { onset in
            EventChip(onset, burning: snapshot.isSeasonalEventUnderWay ? snapshot.buildings.values.count { $0.state == .burning } : nil)
        }
        currentIsland = resolveIsland(in: snapshot) ?? currentIsland.flatMap {
            // Sticky over water: keep showing the previous island, but
            // refresh its aggregates so any new deposits land in the
            // stocks row.
            snapshot.islandSummaries[$0.id]
        }
        currentIslandRival = currentIsland.flatMap { snapshot.rival(onIsland: $0.id)?.displayName }
    }

    /// Walks every building, so only the open iPhone panel asks for it, after `apply`.
    func noteGoodsInUse(_ snapshot: WorldSnapshot) {
        // A rival's island shows no stocks.
        let shown = currentIslandRival == nil ? currentIsland : nil
        let inUse = shown.map { snapshot.goodsInUse(onIsland: $0.id) } ?? []
        if inUse != goodsInUse { goodsInUse = inUse }
    }

    private func resolveIsland(in snapshot: WorldSnapshot) -> IslandSummary? {
        let cameraTile = snapshot.camera.centerTile()
        guard let id = snapshot.island(at: cameraTile) else { return nil }
        return snapshot.islandSummaries[id]
    }

    public var formattedMoney: String {
        Self.formatMoney(money)
    }

    /// Money with locale-grouped digits, e.g. "$1,000" in `en_US`.
    public func formattedMoney(locale: Locale) -> String {
        Self.formatMoney(money, locale: locale)
    }

    /// "$1,234" (or "-$1,234") with locale-grouped digits.
    /// Money grouped the way the player's language groups digits.
    static func formatMoney(_ amount: Int64) -> String {
        formatMoney(amount, locale: Language.current.locale)
    }

    static func formatMoney(_ amount: Int64, locale: Locale) -> String {
        let prefix = amount < 0 ? "-" : ""
        return "\(prefix)$\(abs(amount).formatted(.number.grouping(.automatic).locale(locale)))"
    }

    /// Show why a placement was refused as the HUD's transient message,
    /// replacing any message already showing.
    public func showRejection(_ message: String, now: Date) {
        rejection = (message, now)
        rejectionIsNote = false
    }

    /// News in the refusal's place, such as money that came back.
    func showNote(_ message: String, now: Date) {
        rejection = (message, now)
        rejectionIsNote = true
    }

    func clearRejection() {
        rejection = nil
    }

    /// The rejection message to show at `date`, or nil once it expired.
    public func rejectionMessage(at date: Date) -> String? {
        guard let rejection, date.timeIntervalSince(rejection.shownAt) < Self.rejectionDisplaySeconds else {
            return nil
        }
        return rejection.message
    }

    public var formattedPopulation: String {
        GameText.string("hud.populationValue", population)
    }

    /// Name of the currently displayed island, or nil when the HUD's
    /// island row is hidden (camera never landed on any island).
    public var currentIslandName: String? {
        currentIslandRival.map { GameText.string("hud.rivalIsland", $0) } ?? currentIsland.map { GameText.townName($0.name) }
    }

    /// The First steps capsule is expanded into its card, where it collapses.
    public private(set) var isFirstStepsExpanded = false
    /// The technology the next goal's card sends the research sheet to.
    var researchFocus: Tech?

    /// The player folded the guide, so a wide screen shows the capsule too.
    public private(set) var isFirstStepsFolded = false

    /// The card and the stocks tray don't fit side by side on a phone: one closes the other.
    func expandFirstSteps() {
        isStocksTrayOpen = false
        isFirstStepsExpanded = true
        isFirstStepsFolded = false
    }

    /// Folds the card to make room for something else.
    func collapseFirstSteps() {
        isFirstStepsExpanded = false
    }

    /// The player folded it, which holds on every screen until they open it.
    func foldFirstSteps() {
        collapseFirstSteps()
        isFirstStepsFolded = true
    }

    /// Something else took the build controls' place: the bottom edge ignores taps for a moment.
    func noteSwap(at now: Date) {
        swapShieldsScreen = false
        barsSwappedAt = now
    }

    func openStocksPage(_ good: Good) {
        stocksPageGood = good
    }

    func closeStocksPage() {
        stocksPageGood = nil
    }

    func closeStocksTray() {
        isStocksTrayOpen = false
    }

    public func toggleStocksTray() {
        isStocksTrayOpen.toggle()
        if isStocksTrayOpen { isFirstStepsExpanded = false }
    }

    /// The tray's chips: `stocksRow` while open, empty while closed.
    public var stocksTray: [HUDGoodChip] {
        isStocksTrayOpen ? stocksRow : []
    }

    /// Goods chips to render under the badge row. A chip exists for
    /// every good with non-zero stock OR non-zero capacity on the
    /// current island. Iteration follows `Good.allCases`, which is the
    /// stable catalog order — chips never reshuffle frame-to-frame.
    public var stocksRow: [HUDGoodChip] {
        chips(alsoListing: [])
    }

    /// What the iPhone's panel lists: `stocksRow`, and what ran out with no store to hold it.
    var stocksPanelRow: [HUDGoodChip] {
        chips(alsoListing: goodsInUse)
    }

    private func chips(alsoListing extra: Set<Good>) -> [HUDGoodChip] {
        guard let island = currentIsland, currentIslandRival == nil else { return [] }
        return Good.allCases.compactMap { good in
            let chip = chip(for: good)
            let capacity = island.capacity[good] ?? 0
            guard chip.count >= 1 || capacity > 0 || extra.contains(good) else { return nil }
            return chip
        }
    }

    /// What the current island holds of `good`, listed or not.
    func chip(for good: Good) -> HUDGoodChip {
        let stock = currentIsland?.stockpile[good] ?? 0
        return HUDGoodChip(good: good, count: stock, isShort: stock == 0 && goodsInUse.contains(good))
    }

    /// The goods the island holds, and those it has run out of.
    public var stocksShortList: [HUDGoodChip] {
        stocksPanelRow.filter { $0.count >= 1 || $0.isShort }
    }
}

/// View-model entry for one chip in the HUD stocks row. The view
/// composes this with `GoodIconLoader.image(for:)` to render an
/// `Image + Text` chip.
public struct HUDGoodChip: Hashable, Sendable {
    public let good: Good
    public let count: Int
    /// None left of a good someone on the island needs.
    public let isShort: Bool

    public init(good: Good, count: Int, isShort: Bool = false) {
        self.good = good
        self.count = count
        self.isShort = isShort
    }
}

extension HUDViewModel {
    static func symbol(for phase: TimeOfDay.Phase) -> String {
        switch phase {
        case .night: "moon.stars.fill"
        case .dawn: "sunrise.fill"
        case .day: "sun.max.fill"
        case .dusk: "sunset.fill"
        }
    }
}
