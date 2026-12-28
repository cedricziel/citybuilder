import CityCore

/// How much one Buy or Sell moves: one, five, or all the market allows now.
public enum MarketAmount: String, CaseIterable, Sendable {
    case one, five, max

    var most: Int {
        switch self {
        case .one: 1
        case .five: 5
        case .max: .max
        }
    }
}

/// An open market: the order of its rows, the open good and each good's amount. The session keeps
/// it while the market is open; it is never saved. Spec: `platform-shells` / The market opens on the
/// wanted good, The market remembers the amount (open-market-sheet, design D5, D6).
struct MarketVisit: Equatable, Sendable {
    let townCenter: EntityID
    /// The good the citizens asked for as the market opened.
    let wished: Good?
    /// The listed goods; none moves while the market is open.
    private(set) var goods: [Good]
    private(set) var openGood: Good?
    var showsOtherGoods = false
    /// Where Apple TV's remote starts: the wanted good's Buy, or the first row.
    let firstFocus: MarketTarget
    private var amounts: [Good: MarketAmount] = [:]

    /// `asked` is the good a building site sent the player for: first and open, before the wish.
    init(townCenter: EntityID, market: TownMarketSection, wished: Good?, asked: Good? = nil) {
        self.townCenter = townCenter
        self.wished = wished
        let open = asked ?? wished
        openGood = open
        goods = market.rows.map(\.good)
        if let first = open ?? market.delivery?.good, let index = goods.firstIndex(of: first) {
            goods.insert(goods.remove(at: index), at: 0)
        }
        firstFocus = if let open, goods.first == open, market.row(open)?.canBuy == true {
            .buy
        } else {
            goods.first.map(MarketTarget.row) ?? .done
        }
    }

    func amount(for good: Good) -> MarketAmount {
        amounts[good] ?? (good == wished ? .max : .one)
    }

    mutating func choose(_ amount: MarketAmount, for good: Good) {
        amounts[good] = amount
    }

    /// Opens `good` in place of the one open before, or closes it.
    mutating func toggle(_ good: Good) {
        openGood = openGood == good ? nil : good
    }

    /// Goods that newly belong in the list join at its end.
    mutating func admit(_ market: TownMarketSection) {
        goods += market.rows.map(\.good).filter { !goods.contains($0) }
    }

    func rows(in market: TownMarketSection) -> [TownMarketSection.Row] {
        goods.compactMap(market.row)
    }

    /// The goods under "Other goods".
    func otherRows(in market: TownMarketSection) -> [TownMarketSection.Row] {
        market.otherRows.filter { !goods.contains($0.good) }
    }
}

extension GameSession {
    /// On iPhone the open market is a sheet; elsewhere it is a panel.
    var showsMarketSheet: Bool {
        showsPhonePanels && marketVisit != nil
    }

    /// The wish under the market's heading: the one it opened on, while that lasts.
    var marketWish: Good? {
        world.luxuryWish == nil ? nil : marketVisit?.wished
    }

    /// The urgent banner the market's sheet shows at its bottom. Spec: `platform-shells` / Messages
    /// while the market sheet is open.
    var marketBanner: SessionBanner? {
        guard marketVisit != nil, isBannerShowing, let shown = bannerState, shown.queued.isUrgent else { return nil }
        return shown.banner
    }

    /// Opens the market of the selected town center.
    func openMarket() {
        guard let id = selectedTile.flatMap({ world.occupiedTiles[$0] }) else { return }
        openMarket(at: id, first: nil)
    }

    /// Opens `townCenter`'s market, selected or not, with `good` first and open.
    func openMarket(at townCenter: EntityID, first good: Good?) {
        guard let market = market(at: townCenter), !isMarketCovered(townCenter) else { return }
        marketVisit = MarketVisit(
            townCenter: townCenter, market: market, wished: world.luxuryWish?.chain.good, asked: good
        )
    }

    func closeMarket() {
        marketVisit = nil
    }

    func toggleMarketGood(_ good: Good) {
        marketVisit?.toggle(good)
    }

    func chooseMarketAmount(_ amount: MarketAmount, for good: Good) {
        marketVisit?.choose(amount, for: good)
    }

    /// Buys or sells `amount`, what the button named as it was drawn. The market may allow more by
    /// now; where it allows less, the world trades less.
    func trade(_ direction: TradeDirection, _ good: Good, _ amount: Int) {
        guard marketVisit != nil, amount > 0 else { return }
        tradeAtMarket(direction, good, amount)
    }

    /// Whether the game has stopped for a card or a sheet, the town center trades no more, or an
    /// armed tool or a route has taken its card away. Spec: `platform-shells` / What closes the
    /// market, The market panel on iPad and Mac.
    private func isMarketCovered(_ townCenter: EntityID) -> Bool {
        isGameOver || holdsForCard || chapterCard != nil || isWinSheetPresented || !world.hasMarket(at: townCenter)
            || !isBuildingCardOpen
    }

    /// Closes the market before what covers it shows. The pause menu closes it as it opens.
    func closeMarketIfCovered() {
        if let id = marketVisit?.townCenter, isMarketCovered(id) { closeMarket() }
    }

    /// A tick may bring a new good into the list, or end the market.
    func refreshMarket() {
        closeMarketIfCovered()
        guard var visit = marketVisit, let market = townMarket else { return }
        visit.admit(market)
        // Writing an unchanged visit would redraw the HUD on every tick.
        if visit != marketVisit { marketVisit = visit }
    }
}
