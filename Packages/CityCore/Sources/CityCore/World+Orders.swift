import Foundation

/// Orders: issuing, the board and settlement. Spec: `orders`. A separate
/// system with its own tick step; it never draws from the world's RNG.
extension World {
    private static let seasonTicks = CalendarState.ticksPerSeason

    /// After the calendar, before the goals: advances shipments, settles
    /// orders, and at a season boundary issues new ones (design D10).
    mutating func runOrderSystem(answered: Bool = false, events: inout [WorldEvent]) {
        guard calendar.isActive, !economy.gameOver else { return }
        guard !orders.orders.isEmpty || tickCount.isMultiple(of: Self.seasonTicks) else { return }
        advanceOrderShipments()
        settleOrders(answered: answered, events: &events)
        guard tickCount > 0, tickCount.isMultiple(of: Self.seasonTicks) else { return }
        issueOrders(events: &events)
    }

    // MARK: - Queries

    public func order(_ id: OrderID) -> Order? {
        orders.orders.first { $0.id == id }
    }

    /// The board's order: accepted orders first, then offers, each by
    /// deadline and then number.
    public var boardOrders: [Order] {
        orders.orders.filter(\.state.isOpen).sorted {
            ($0.state == .offered ? 1 : 0, $0.deadlineTick, $0.id) < ($1.state == .offered ? 1 : 0, $1.deadlineTick, $1.id)
        }
    }

    /// An offer the player could accept now.
    public func canAccept(_ order: Order) -> Bool {
        order.state == .offered && (!order.issuer.isBoardOrder || acceptedOrderCount < OrderRules.maxAccepted)
    }

    /// The start of the next season at which the crown may ask. It asks nothing when the town
    /// has nothing to spare or the board is full.
    public var nextCrownOrderTick: UInt64 {
        let season = max(Int(tickCount / Self.seasonTicks) + 1, OrderRules.firstSeason)
        let past = (season - OrderRules.firstSeason) % crownOrderEvery
        return UInt64(past == 0 ? season : season + crownOrderEvery - past) * Self.seasonTicks
    }

    /// Seasons between the crown's orders.
    private var crownOrderEvery: Int {
        max(1, (age.orderEvery * difficulty.orderCadencePercent + 50) / 100)
    }

    /// Accepted crown and rival orders: town orders sit outside the limit.
    public var acceptedOrderCount: Int {
        orders.orders.count { $0.state == .accepted && $0.issuer.isBoardOrder }
    }

    // MARK: - Settlement

    private mutating func settleOrders(answered: Bool, events: inout [WorldEvent]) {
        for index in orders.orders.indices {
            let order = orders.orders[index]
            switch order.state {
            case .accepted where order.delivered >= order.quantity:
                fulfil(index, events: &events)
            case .accepted where tickCount > order.deadlineTick:
                fail(index, events: &events)
            // The tick that applies an answer takes no other offer away, so that the player
            // can still take it up; none outlives its deadline for that.
            case .offered where tickCount >= order.offerEndsTick && !(answered && tickCount <= order.deadlineTick):
                expire(index, events: &events)
            default:
                break
            }
        }
        trimClosedOrders()
    }

    private mutating func fulfil(_ index: Int, events: inout [WorldEvent]) {
        let order = orders.orders[index]
        close(index, as: .fulfilled)
        economy.credit(order.reward)
        orders.favour.adjust(order.issuer, by: order.favourGain)
        if order.issuer.isBoardOrder {
            orders.fulfilledCount += 1
        }
        events.append(.orderFulfilled(order: order.id, reward: order.reward))
    }

    /// Costs favour, never money; what was delivered was paid for already.
    mutating func fail(_ index: Int, events: inout [WorldEvent]) {
        let order = orders.orders[index]
        close(index, as: .failed)
        orders.favour.adjust(order.issuer, by: -order.favourLoss)
        if order.issuer.isBoardOrder {
            orders.failedCount += 1
        }
        events.append(.orderFailed(order: order.id))
    }

    mutating func expire(_ index: Int, events: inout [WorldEvent]) {
        close(index, as: .expired)
        events.append(.orderExpired(order: orders.orders[index].id))
    }

    private mutating func trimClosedOrders() {
        // A festival's orders stay until it is held or called off.
        let festival = Set(seasonalEvents.festival?.orders ?? [])
        let closed = orders.orders.filter { !$0.state.isOpen && !festival.contains($0.id) }
        guard closed.count > OrderRules.closedOrdersKept else { return }
        // The longest closed first, so what has just closed is still there to be shown.
        let oldestFirst = closed.sorted { ($0.closedTick ?? 0, $0.id) < ($1.closedTick ?? 0, $1.id) }
        let drop = Set(oldestFirst.prefix(closed.count - OrderRules.closedOrdersKept).map(\.id))
        orders.orders.removeAll { drop.contains($0.id) }
    }

    private mutating func close(_ index: Int, as state: OrderState) {
        orders.orders[index].state = state
        orders.orders[index].closedTick = tickCount
    }

    // MARK: - Commands

    mutating func applyAcceptOrder(_ id: OrderID, events: inout [WorldEvent]) {
        guard let index = orderIndex(id), canAccept(orders.orders[index]) else { return }
        orders.orders[index].state = .accepted
        events.append(.orderAccepted(order: id))
    }

    mutating func applyDeclineOrder(_ id: OrderID) {
        guard let index = orderIndex(id), orders.orders[index].state == .offered else { return }
        close(index, as: .declined)
    }

    /// Only an accepted order with nothing sent or delivered can be given up.
    mutating func applyAbandonOrder(_ id: OrderID, events: inout [WorldEvent]) {
        guard let index = orderIndex(id), orders.orders[index].state == .accepted,
              orders.orders[index].delivered == 0, !orders.shipments.contains(where: { $0.order == id })
        else { return }
        fail(index, events: &events)
    }

    func orderIndex(_ id: OrderID) -> Int? {
        orders.orders.firstIndex { $0.id == id }
    }

    // MARK: - Issuing

    private mutating func issueOrders(events: inout [WorldEvent]) {
        let season = Int(tickCount / Self.seasonTicks)
        guard season >= OrderRules.firstSeason else { return }
        if (season - OrderRules.firstSeason).isMultiple(of: crownOrderEvery) {
            issueCrownOrder(events: &events)
        }
        let slots = rivals.sorted { $0.id < $1.id }
            .filter { (season + Int($0.id)).isMultiple(of: OrderRules.rivalEverySeasons) && canShip(to: $0) }
        for rival in slots {
            issueRivalOrder(for: rival, events: &events)
        }
    }

    /// Whether the player could deliver to `rival`, which takes goods at its port only.
    private func canShip(to rival: RivalTown) -> Bool {
        func hasPort(_ owner: Owner) -> Bool {
            buildings.values.contains { $0.kind == .port && $0.state == .operational && $0.owner == owner }
        }
        return ships.values.contains { $0.owner == .player } && hasPort(.player) && hasPort(rival.owner)
    }

    private var offerCount: Int {
        orders.orders.count { $0.state == .offered && $0.issuer.isBoardOrder }
    }

    private mutating func issueCrownOrder(events: inout [WorldEvent]) {
        guard offerCount < OrderRules.boardSize else { return }
        let capacity = orderStoreCapacity(forCrown: true)
        // Food a hungry town hands over comes off its own tables.
        let hungry = isAHouseShortOfFood
        var candidates = OrderTemplate.allCases
            .filter { $0.issuer == .crown && isAvailable($0) && !(hungry && $0.good == .food) }
            .compactMap { template in orderQuantity(for: template, storeCapacity: capacity).map { (template, $0) } }
        let last = orders.orders.last { $0.issuer == .crown }?.good
        let others = candidates.filter { $0.0.good != last }
        if !others.isEmpty { candidates = others }
        issue(from: candidates, by: .crown, events: &events)
    }

    /// Whether one of the player's houses went short of food at its last meal.
    private var isAHouseShortOfFood: Bool {
        populations.contains { id, house in house.isShort(.food) && buildings[id]?.owner == .player }
    }

    private mutating func issueRivalOrder(for rival: RivalTown, events: inout [WorldEvent]) {
        guard offerCount < OrderRules.boardSize,
              !orders.orders.contains(where: { $0.issuer == .rival(rival.id) && $0.state.isOpen })
        else { return }
        let stock = rivalStock(rival.id)
        let capacity = orderStoreCapacity(forCrown: false)
        let candidates = OrderTemplate.allCases
            .filter { $0.issuer == .rival && isAvailable($0) && RivalMarket.buyQuantity(of: $0.good, stock: stock) > 0 }
            .compactMap { template in orderQuantity(for: template, storeCapacity: capacity).map { (template, $0) } }
            .filter { Int64($0.1) * $0.0.good.rivalBuyPrice <= rival.treasury }
        issue(from: candidates, by: .rival(rival.id), events: &events)
    }

    private func isAvailable(_ template: OrderTemplate) -> Bool {
        template.minAge.map { age >= $0 } ?? true
    }

    private mutating func issue(from candidates: [(OrderTemplate, Int)], by issuer: OrderIssuer, events: inout [WorldEvent]) {
        guard !candidates.isEmpty else { return }
        var rng = DeterministicRNG(seed: seed &+ UInt64(orders.nextOrderRaw) &* 0x9E37_79B9_7F4A_7C15)
        let (template, quantity) = candidates[Int(rng.next() % UInt64(candidates.count))]
        let window = max(1, (template.seasons * difficulty.orderWindowPercent + 50) / 100)
        offer(
            template, by: issuer, quantity: quantity,
            offerEndsTick: tickCount + UInt64(OrderRules.offerSeasons) * Self.seasonTicks,
            deadlineTick: tickCount + UInt64(window) * Self.seasonTicks, events: &events
        )
    }

    /// Puts a new offer on the board, paying the template's reward on its
    /// good's base price, and returns its number.
    @discardableResult
    mutating func offer( // swiftlint:disable:this function_parameter_count
        _ template: OrderTemplate, by issuer: OrderIssuer, quantity: Int, offerEndsTick: UInt64, deadlineTick: UInt64,
        events: inout [WorldEvent]
    ) -> OrderID {
        let order = Order(
            id: orders.nextOrderRaw, template: template, issuer: issuer, good: template.good, quantity: quantity,
            reward: Int64(quantity) * template.good.basePrice * Int64(template.rewardPercent) / 100,
            favourGain: template.favourGain, favourLoss: template.favourLoss, issuedTick: tickCount,
            offerEndsTick: offerEndsTick, deadlineTick: deadlineTick
        )
        orders.nextOrderRaw += 1
        orders.orders.append(order)
        events.append(.orderOffered(order: order.id, issuer: issuer))
        return order.id
    }

    // MARK: - Size

    /// The quantity `template` would ask for now, nil when the town does
    /// not make enough of the good (design D5).
    func orderQuantity(for template: OrderTemplate, storeCapacity: Int) -> Int? {
        guard let units = recentOrderUnits(for: template) else { return nil }
        let scaled = units * difficulty.orderSizePercent / 100
        let cap = storeCapacity * OrderRules.storeCapPercent / 100
        let quantity = min(scaled, template.maxUnits, cap)
        return quantity >= template.minUnits ? quantity : nil
    }

    /// The template's size of the town's spare output of its good over the
    /// last closed seasons, scaled to its window; nil when there was none.
    func recentOrderUnits(for template: OrderTemplate) -> Int? {
        let closed = statistics.seasons.suffix(OrderRules.outputWindowSeasons)
        let recent = closed.reduce(0) { $0 + ($1.goods[template.good]?.spare ?? 0) }
        guard !closed.isEmpty, recent > 0 else { return nil }
        return recent * template.seasons * template.sizePercent / (closed.count * 100)
    }

    /// What the player's stores can hold of `good`: the stores a crown
    /// shipment can reach, or every store for a rival, whose goods go by ship.
    func orderStoreCapacity(forCrown: Bool) -> Int {
        let stores = forCrown ? crownReachableStores().map(\.id) : goodsBuffers(of: .player).filter { $0.state == .operational }.map(\.id)
        return stores.reduce(0) { $0 + (stockpiles[$1]?.capacity ?? 0) }
    }

    // MARK: - Favour perks

    /// Research cost saved by the crown's favour, in percent.
    var crownResearchDiscountPercent: Int {
        OrderRules.crownResearchDiscountPercent[OrderRules.step(of: orders.favour.crown)]
    }

    /// Price improvement at rival `id`'s port, in percent.
    func rivalPriceBonusPercent(_ id: RivalID) -> Int {
        OrderRules.rivalPriceBonusPercent[OrderRules.step(of: orders.favour.value(for: .rival(id)))]
    }

    /// The unit price at rival `id`'s port from the player's side, with
    /// favour. Spec: `rival-trade` / Favour improves a rival's prices.
    func rivalPrice(_ good: Good, _ direction: TradeDirection, from id: RivalID) -> Int64 {
        good.rivalPrice(direction, bonusPercent: rivalPriceBonusPercent(id))
    }
}
