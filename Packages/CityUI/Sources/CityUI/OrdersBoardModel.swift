import CityCore
import Foundation

/// Headless model of the order board. Spec: `platform-shells` / Order
/// board.
public struct OrdersBoardModel: Equatable {
    public struct Card: Equatable, Identifiable {
        public let id: OrderID
        public let issuerName: String
        public let issuerColourHex: String
        public let title: String
        public let good: Good
        /// Follows `quantity`.
        public let goodName: String
        public let quantity: Int
        /// "by Autumn 1203".
        public let deadline: String
        public let reward: String
        /// "+2 favour".
        public let favour: String
        /// "If missed: favour −2"; nil where missing it costs none.
        public let missNote: String?
        public let isAccepted: Bool
        /// A rival's order, filled by ship at its port.
        public let byShip: Bool
        /// One of the town's two festival orders: no money or favour, and
        /// outside the limit of accepted orders.
        public let isFestival: Bool
        /// 0...1 of the quantity in the stores or delivered; accepted orders only.
        public let progress: Double
        /// What the card says about stock, delivery or when the offer ends.
        public let status: String
        public let canAccept: Bool
        public let canSend: Bool
        public let canAbandon: Bool
        /// False on a missed or given-up card, whose note takes favour away.
        public let showsFavour: Bool
        /// Why the order is over, on a card that only holds its place; nil while it is open.
        public let closedNote: String?
        /// What an accepted order by ship says to do.
        public var shipNote: String?
        /// Its ship words ask for a route.
        var needsRoute = false
        /// The lines an order by ship keeps room for.
        var shipRoom: OrderShipWords.Room?
        /// What an offer by ship will say once accepted.
        var shipHint: String?

        /// What missing costs no longer matters on a closed card.
        var showsMissNote: Bool {
            closedNote == nil
        }

        /// What VoiceOver reads on a short card's amount line, led by the title the card leaves out.
        var spokenAmount: String {
            [
                title, "\(quantity) \(GameText.inSentence(goodName))", reward, showsFavour ? favour : nil,
                showsMissNote ? missNote : nil
            ].compactMap(\.self).joined(separator: ", ")
        }
    }

    public struct FavourRow: Equatable, Identifiable {
        public let id: String
        public let name: String
        public let colourHex: String
        public let value: Int
        public let step: Int
        public let perk: String
    }

    public let cards: [Card]
    /// What a board without cards says.
    public let emptyText: String
    /// Shown while the town waits for an answer to an offer.
    public let waitNote: String?
    public let favour: [FavourRow]
    /// What favour is for.
    let favourNote: String
    public let acceptedCount: Int
    /// The game is over: every control is disabled.
    public let isLocked: Bool

    /// "2 offers", beside a short board's title; nil with none waiting.
    var offerCountText: String? {
        let count = cards.count { !$0.isAccepted && $0.closedNote == nil }
        return count > 0 ? GameText.string("orders.offerCount", count) : nil
    }

    /// The crown's colour on the board: gold, like the player's own.
    static let crownColourHex = RivalColour.playerHex

    /// `places` keeps an open board's cards where they were; nil for a board opened now.
    init(world: World, places: BoardPlaces?, locale: Locale = Language.current.locale) {
        isLocked = world.isBankrupt
        acceptedCount = world.acceptedOrderCount
        let locked = isLocked
        cards = (places?.following(world) ?? Self.freshOrders(in: world))
            .map { Self.card($0, in: world, locked: locked, locale: locale) }
        favour = Self.favourRows(in: world)
        favourNote = GameText.string(world.rivals.isEmpty ? "orders.favour.note.crown" : "orders.favour.note")
        emptyText = Self.emptyText(in: world)
        waitNote = !isLocked && world.hasAcceptableOffer ? GameText.string("orders.waiting") : nil
    }

    /// "Yet" only before the first season orders are issued in: after it the board may well
    /// have had offers, and says when the crown may ask.
    private static func emptyText(in world: World) -> String {
        guard world.tickCount >= UInt64(OrderRules.firstSeason) * CalendarState.ticksPerSeason else {
            return GameText.string("orders.empty")
        }
        return GameText.string("orders.empty.later", GameText.date(world.calendar.date(atTick: world.nextCrownOrderTick)))
    }

    public init(world: World, locale: Locale = Language.current.locale) {
        self.init(world: world, places: nil, locale: locale)
    }

    /// A newly opened board: the orders missed in the last season, then the open ones.
    static func freshOrders(in world: World) -> [Order] {
        let missed = world.orders.orders.filter { order in
            order.wasMissed && world.tickCount < (order.closedTick ?? 0) + CalendarState.ticksPerSeason
        }
        return missed + world.boardOrders
    }

    static func name(of issuer: OrderIssuer, in world: World) -> String {
        switch issuer {
        // The order banners' crown sentences (banner.order.*.crown) name it the same way.
        case .crown: GameText.string("orders.issuer.crown")
        case let .rival(id): world.rival(id)?.displayName ?? GameText.string("orders.issuer.rival", "\(id)")
        case .town: GameText.string("orders.issuer.town")
        }
    }

    static func colourHex(of issuer: OrderIssuer, in world: World) -> String {
        switch issuer {
        case .crown, .town: crownColourHex
        case let .rival(id): world.rival(id)?.colour.hex ?? crownColourHex
        }
    }

    /// "by Spring 1203": the date of the season the window ends in.
    static func deadlineText(_ order: Order, in world: World) -> String {
        deadlineText(order, calendar: world.calendar)
    }

    static func deadlineText(_ order: Order, calendar: CalendarState) -> String {
        GameText.string("orders.deadline", GameText.date(calendar.date(atTick: order.deadlineTick &- 1)))
    }

    private static func card(_ order: Order, in world: World, locked: Bool, locale: Locale) -> Card {
        // A closed card keeps the shape it had, so a failed or filled order stays an accepted one.
        let isAccepted = [.accepted, .failed, .fulfilled].contains(order.state)
        let isOpen = order.state.isOpen
        let byShip = !order.issuer.deliversToTownCenter
        let isFestival = !order.issuer.isBoardOrder
        let inTransit = world.orders.shipments.filter { $0.order == order.id }.reduce(0) { $0 + $1.amount }
        let dispatch = world.orderDispatch(for: order.id)
        var canSend = false
        if case .ready = dispatch { canSend = true }
        var progress = Double(order.delivered + inTransit) / Double(max(order.quantity, 1))
        var status = ""
        if !isAccepted {
            status = byShip
                ? OrderShipWords.offerStatus(order, to: name(of: order.issuer, in: world), in: world)
                : GameText.string("orders.offerEnds", OrderShipWords.lastOfferSeason(order, in: world))
        } else if byShip {
            status = GameText.string("orders.deliveredByShip", order.delivered, order.quantity)
        } else if order.delivered > 0 || inTransit > 0 {
            status = GameText.string("orders.delivered", order.delivered, order.quantity)
            if inTransit > 0 { status += GameText.string("orders.onTheRoad", inTransit) }
        } else if case .unavailable(.noRoad) = dispatch {
            status = GameText.string("orders.noTownCenter")
        } else {
            let stored = world.orderAvailable(for: order.id)
            status = GameText.string("orders.inStores", stored, order.quantity)
            progress = Double(stored) / Double(max(order.quantity, 1))
            if case .unavailable(.late) = dispatch { status += GameText.string("orders.tooLate") }
        }
        var card = Card(
            id: order.id,
            issuerName: name(of: order.issuer, in: world),
            issuerColourHex: colourHex(of: order.issuer, in: world),
            title: order.template.title,
            good: order.good,
            goodName: order.good.name(counting: order.quantity),
            quantity: order.quantity,
            deadline: deadlineText(order, in: world),
            reward: isFestival ? GameText.string("orders.festivalReward") : HUDViewModel.formatMoney(order.reward, locale: locale),
            favour: isFestival ? GameText.string("orders.noFavour") : GameText.string("orders.favourGain", order.favourGain),
            missNote: !isFestival && order.favourLoss > 0 ? GameText.string("orders.missCost", order.favourLoss) : nil,
            isAccepted: isAccepted,
            byShip: byShip,
            isFestival: isFestival,
            progress: isAccepted ? min(1, progress) : 0,
            status: status,
            canAccept: !locked && world.canAccept(order),
            canSend: !locked && isOpen && canSend,
            canAbandon: !locked && order.state == .accepted && order.delivered == 0 && inTransit == 0,
            showsFavour: order.state != .failed,
            closedNote: closedNote(of: order)
        )
        if case let .rival(rival) = order.issuer {
            let town = name(of: order.issuer, in: world)
            card.shipRoom = OrderShipWords.room(order, to: town, in: world)
            let words = OrderShipWords.note(order, rival: rival, to: town, in: world)
            if isAccepted { card.shipNote = words }
            if order.state == .offered { card.shipHint = words }
            card.needsRoute = isAccepted && OrderShipWords.needsRoute(order, rival: rival, in: world)
        }
        return card
    }

    private static func closedNote(of order: Order) -> String? {
        switch order.state {
        case .offered, .accepted: nil
        case .expired: GameText.string("orders.closed.expired")
        case .declined: GameText.string("orders.closed.declined")
        case .fulfilled: GameText.string("orders.closed.filled")
        case .failed:
            // The town's festival orders cost no favour.
            switch (order.wasMissed, order.favourLoss > 0) {
            case (true, true): GameText.string("orders.closed.missed", order.favourLoss)
            case (true, false): GameText.string("orders.closed.missedTown")
            case (false, true): GameText.string("orders.closed.abandoned", order.favourLoss)
            case (false, false): GameText.string("orders.closed.abandonedTown")
            }
        }
    }

    private static func favourRows(in world: World) -> [FavourRow] {
        let crown = favourRow(
            id: "crown", name: GameText.string("orders.issuer.crown"), colourHex: crownColourHex, value: world.orders.favour.crown,
            perks: OrderRules.crownResearchDiscountPercent.map { GameText.string("orders.perk.research", $0) }
        )
        let rivals = world.rivals.map { rival in
            favourRow(
                id: "rival-\(rival.id)", name: rival.displayName, colourHex: rival.colour.hex,
                value: world.orders.favour.value(for: .rival(rival.id)),
                perks: OrderRules.rivalPriceBonusPercent.map { GameText.string("orders.perk.prices", $0) }
            )
        }
        return [crown] + rivals
    }

    /// `perks` has one phrase per step, the first for step 0 (no perk).
    private static func favourRow(id: String, name: String, colourHex: String, value: Int, perks: [String]) -> FavourRow {
        let step = OrderRules.step(of: value)
        let perk = step == 0
            ? GameText.string("orders.nextStep", OrderRules.stepThresholds[0], perks[1])
            : perks[step].prefix(1).uppercased() + perks[step].dropFirst()
        return FavourRow(id: id, name: name, colourHex: colourHex, value: value, step: step, perk: perk)
    }
}

/// Where the open board's cards stand: none moves or goes while it is open, so a tap can't land on
/// another order. Spec: `platform-shells` / Cards keep their places.
struct BoardPlaces: Equatable {
    /// The cards' orders, top to bottom, each as last seen: the world keeps only so many closed ones.
    private var orders: [Order]
    /// The number of the next order to be issued, which will stand below these.
    private var nextID: OrderID

    init(world: World) {
        orders = OrdersBoardModel.freshOrders(in: world)
        nextID = world.orders.nextOrderRaw
    }

    /// Takes in what has happened to the orders since it last did.
    mutating func follow(_ world: World) {
        orders = following(world)
        nextID = world.orders.nextOrderRaw
    }

    /// The cards as they stand in `world`.
    func following(_ world: World) -> [Order] {
        orders.map { world.order($0.id) ?? $0 }
            + world.orders.orders.filter { $0.id >= nextID }.sorted { $0.id < $1.id }
    }
}

/// The HUD's orders entry: the open count and whether an offer waits.
/// Spec: `platform-shells` / Orders chip in the HUD.
public struct OrdersChipModel: Equatable {
    public let accepted: Int
    public let hasOffer: Bool

    /// Nil without an active calendar, where no orders are issued.
    public init?(world: World) {
        guard world.calendar.isActive else { return nil }
        accepted = world.acceptedOrderCount
        hasOffer = world.orders.orders.contains { $0.state == .offered }
    }

    /// "Orders 1/2".
    public var label: String {
        GameText.string("orders.chip", accepted, OrderRules.maxAccepted)
    }

    public var accessibilityLabel: String {
        GameText.string("orders.chip.a11y", accepted, OrderRules.maxAccepted) + (hasOffer ? GameText.string("orders.chip.offerWaits") : "")
    }
}

/// Giving up an order, waiting for the player's yes. Spec: `orders` / The player accepts,
/// declines and abandons orders.
struct AbandonRequest: Equatable {
    let id: OrderID
    /// "Give up the order for 19 planks?"
    let title: String
    /// What it costs.
    let message: String

    init(_ order: Order, in world: World) {
        id = order.id
        title = GameText.string(
            "orders.abandon.title", order.quantity, InspectorViewModel.goodName(order.good, counting: order.quantity)
        )
        message = switch order.issuer {
        case _ where order.favourLoss == 0: GameText.string("orders.abandon.free")
        case .crown, .town: GameText.string("orders.abandon.cost.crown", order.favourLoss)
        case .rival:
            GameText.string("orders.abandon.cost.rival", OrdersBoardModel.name(of: order.issuer, in: world), order.favourLoss)
        }
    }
}

extension World {
    var hasAcceptableOffer: Bool {
        orders.orders.contains(where: canAccept)
    }
}

extension GameSession {
    /// The open board holds the game while an offer waits for an answer, or while it asks about
    /// giving an order up, so that no offer runs out meanwhile. A command of the player's lets
    /// one tick through, which applies it. Spec: `platform-shells` / The town waits while an
    /// offer is on the open board.
    var holdsForOrders: Bool {
        isOrdersPresented && !isGameOver && !world.hasPlayerCommandPending
            && (abandonRequest != nil || world.hasAcceptableOffer)
    }

    /// Asks before an order is given up.
    func requestAbandon(_ id: OrderID) {
        guard !isGameOver, let order = world.order(id) else { return }
        abandonRequest = AbandonRequest(order, in: world)
    }

    func confirmAbandon(_ request: AbandonRequest) {
        abandonRequest = nil
        abandonOrder(request.id)
    }
}

public extension GameSession {
    var ordersBoard: OrdersBoardModel {
        OrdersBoardModel(world: world, places: boardPlaces)
    }

    var ordersChip: OrdersChipModel? {
        OrdersChipModel(world: world)
    }

    func acceptOrder(_ id: OrderID) {
        enqueue(.acceptOrder(id))
    }

    func declineOrder(_ id: OrderID) {
        enqueue(.declineOrder(id))
    }

    func abandonOrder(_ id: OrderID) {
        enqueue(.abandonOrder(id))
    }

    func sendOrder(_ id: OrderID) {
        enqueue(.dispatchOrder(id))
    }

    /// Opens or closes the board. Where it replaces the inspector, opening
    /// it clears the selection. Spec: `platform-shells` / Order board layout.
    func toggleOrdersBoard() {
        if !isOrdersPresented, showsPhonePanels {
            // Before the board opens: emptying the place must not close it again.
            closePhonePanel()
            hud.collapseFirstSteps()
        }
        isOrdersPresented.toggle()
        if isOrdersPresented, ordersReplaceInspector {
            selectedTile = nil
        }
    }
}
