import Testing
@testable import CityCore

// Scenarios from openspec/changes/load-up-to-what-the-route-wants
// (sea-transport / Manifest actions; rival-trade / Trading at a rival port).

private let buy: [ManifestAction] = [.loadUpTo(good: .wood, qty: 20)]
private let unload: [ManifestAction] = [.unloadUpTo(good: .wood, qty: 20)]

/// A ship on a route home, then to the rival, that docks where a test says.
private struct Round {
    var fixture = TradeFixture()
    var ship = EntityID(raw: 0)

    init(home: [ManifestAction] = unload, rival: [ManifestAction] = buy, cargo: [Good: Int] = [:]) {
        fixture.setStock([.wood: 80])
        fixture.world.economy.balance = 1000
        ship = fixture.dockShip(at: fixture.playerPort, actions: home, cargo: cargo)
        if let route = fixture.world.ships[ship]?.routeID {
            fixture.world.routes[route]?.manifest[fixture.rivalPort] = rival
        }
    }

    /// Docks at stop 0 (home) or 1 (the rival) and runs the ship system once.
    @discardableResult
    mutating func dock(at stop: Int) -> Ship? {
        fixture.world.ships[ship]?.state = .docked
        fixture.world.ships[ship]?.waypointIdx = stop
        fixture.world.ships[ship]?.dockedManifestIndex = 0
        fixture.world.ships[ship]?.dockedTicksWaited = 0
        _ = fixture.dock()
        return fixture.world.ships[ship]
    }

    mutating func fillHome(leaving room: Int) {
        let port = fixture.playerPort
        let free = fixture.world.stockpiles[port]?.room(for: .wood) ?? 0
        _ = fixture.world.stockpiles[port]?.deposit(.wood, amount: free - room)
    }

    var onBoard: Int {
        fixture.world.ships[ship]?.cargo[.wood] ?? 0
    }

    var paid: Int64 {
        1000 - fixture.world.economy.balance
    }

    /// Replaces what each side holds. A rival stops buying a good at its target, so it starts each lap without it.
    mutating func restock(home: [Good: Int], rival: [Good: Int]) {
        fixture.setStock(home, in: fixture.playerPort)
        fixture.setStock([:], in: fixture.townCenter)
        fixture.setStock([:], in: fixture.rivalPort)
        fixture.setStock(rival)
    }
}

@Test("scenario: a full home port does not grow the load")
func scenarioAFullHomePortDoesNotGrowTheLoad() {
    var round = Round()
    round.fillHome(leaving: 0)
    round.dock(at: 1)
    let first = round.paid
    for _ in 0 ..< 3 {
        round.dock(at: 0)
        let ship = round.dock(at: 1)
        // Nothing is missing, so the ship does not wait at the rival's port.
        #expect(ship?.state == .sailing)
        #expect(ship?.dockedTicksWaited == 0)
    }
    #expect(round.onBoard == 20)
    #expect(first > 0)
    #expect(round.paid == first)
}

@Test("scenario: a load buys only what was unloaded")
func scenarioALoadBuysOnlyWhatWasUnloaded() {
    var round = Round()
    round.dock(at: 1)
    let full = round.paid
    round.fillHome(leaving: 5)
    round.dock(at: 0)
    #expect(round.onBoard == 15)
    round.dock(at: 1)
    #expect(round.onBoard == 20)
    #expect(round.paid == full + full / 4)
}

@Test("scenario: two buying stops carry both loads")
func scenarioTwoBuyingStopsCarryBothLoads() {
    var round = Round(home: buy)
    let port = round.fixture.playerPort
    _ = round.fixture.world.stockpiles[port]?.deposit(.wood, amount: 45)
    round.dock(at: 0)
    #expect(round.onBoard == 20)
    round.dock(at: 1)
    #expect(round.onBoard == 40)
    // The next lap finds everything on board.
    round.dock(at: 0)
    round.dock(at: 1)
    #expect(round.onBoard == 40)
}

@Test("scenario: a load at the player's port fills up to the amount")
func scenarioALoadAtThePlayersPortFillsUp() {
    var round = Round(home: buy, rival: unload, cargo: [.wood: 15])
    let port = round.fixture.playerPort
    _ = round.fixture.world.stockpiles[port]?.deposit(.wood, amount: 30)
    round.dock(at: 0)
    #expect(round.onBoard == 20)
    #expect(round.fixture.world.stockpiles[port]?.quantity(of: .wood) == 25)
}

@Test("two loads of one good at one stop add up")
func twoLoadsAtOneStopAddUp() {
    var round = Round(rival: buy + buy)
    round.dock(at: 1)
    #expect(round.onBoard == 40)
    round.dock(at: 1)
    #expect(round.onBoard == 40)
}

/// Two manifest lines that load the same good at one stop: at the player's
/// port, or buying at a rival's. The other stop takes it all.
private struct TwiceLoaded {
    var round: Round
    let loading: Int

    init(atRival: Bool) {
        let load: [ManifestAction] = [.loadUpTo(good: .planks, qty: 30), .loadUpTo(good: .planks, qty: 10)]
        let unload: [ManifestAction] = [.unloadUpTo(good: .planks, qty: 40)]
        round = atRival ? Round(home: unload, rival: load) : Round(home: load, rival: unload)
        loading = atRival ? 1 : 0
        round.fixture.world.economy.balance = 10000
        // Unloading away from home needs a second port of the player's.
        if !atRival { round.fixture.world.buildings[round.fixture.rivalPort]?.owner = .player }
    }

    /// Leaves `planks` to be had where the ship loads, and empties the other stop.
    mutating func restock(_ planks: Int) {
        // A rival keeps its reserve back.
        let onSale: [Good: Int] = [.planks: planks + RivalMarket.sellReserve]
        round.restock(home: loading == 0 ? [.planks: planks] : [:], rival: loading == 1 ? onSale : [:])
    }

    /// Adds to the emptied loading stop.
    mutating func arrive(_ planks: Int) {
        if loading == 1 { return round.fixture.setStock([.planks: planks + RivalMarket.sellReserve]) }
        _ = round.fixture.world.stockpiles[round.fixture.playerPort]?.deposit(.planks, amount: planks)
    }

    mutating func unload() -> Ship? {
        round.dock(at: 1 - loading)
    }
}

@Test("scenario: two loads of one good at a stop add up, lap after lap", arguments: [false, true])
func scenarioTwoLoadsOfOneGoodAddUp(atRival: Bool) {
    var trip = TwiceLoaded(atRival: atRival)
    for lap in 1 ... 2 {
        trip.restock(60)
        let ship = trip.round.dock(at: trip.loading)
        #expect(ship?.cargo == [.planks: 40], "lap \(lap)")
        #expect(ship?.state == .sailing, "lap \(lap)")
        #expect(trip.unload()?.cargo == [:], "lap \(lap)")
    }
}

@Test("scenario: the second load waits for what is not there yet", arguments: [false, true])
func scenarioTheSecondLoadWaits(atRival: Bool) {
    var trip = TwiceLoaded(atRival: atRival)
    for lap in 1 ... 2 {
        trip.restock(30)
        let waiting = trip.round.dock(at: trip.loading)
        #expect(waiting?.cargo == [.planks: 30], "lap \(lap)")
        #expect(waiting?.state == .docked, "lap \(lap)")
        trip.arrive(10)
        _ = trip.round.fixture.dock()
        let ship = trip.round.fixture.world.ships[trip.round.ship]
        #expect(ship?.cargo == [.planks: 40], "lap \(lap)")
        #expect(ship?.state == .sailing, "lap \(lap)")
        #expect(trip.unload()?.cargo == [:], "lap \(lap)")
    }
}

@Test("scenario: each good fills up to its own loads, lap after lap")
func scenarioEachGoodFillsUpToItsOwnLoads() {
    var round = Round(
        home: [.unloadUpTo(good: .planks, qty: 20), .loadUpTo(good: .food, qty: 20)],
        rival: [.unloadUpTo(good: .food, qty: 20), .loadUpTo(good: .planks, qty: 20)],
        cargo: [.food: 20]
    )
    for lap in 1 ... 3 {
        round.restock(home: [.food: 40], rival: [.planks: 80])
        #expect(round.dock(at: 1)?.cargo == [.planks: 20], "lap \(lap) at the rival")
        #expect(round.dock(at: 0)?.cargo == [.food: 20], "lap \(lap) at home")
    }
}

@Test("scenario: two goods bought at one stop keep their own amounts")
func scenarioTwoGoodsBoughtAtOneStopKeepTheirAmounts() {
    var round = Round(
        home: [.unloadUpTo(good: .planks, qty: 20), .unloadUpTo(good: .food, qty: 20)],
        rival: [.loadUpTo(good: .planks, qty: 20), .loadUpTo(good: .food, qty: 20)]
    )
    for lap in 1 ... 3 {
        round.restock(home: [:], rival: [.planks: 80, .food: 80])
        #expect(round.dock(at: 1)?.cargo == [.planks: 20, .food: 20], "lap \(lap) at the rival")
        #expect(round.dock(at: 0)?.cargo == [:], "lap \(lap) at home")
    }
}

@Test("scenario: an unload of nothing is done at once, at either port", arguments: [0, 1])
func scenarioAnUnloadOfNothingIsDoneAtOnce(stop: Int) {
    let actions: [ManifestAction] = [.unloadUpTo(good: .planks, qty: 20), .loadUpTo(good: .food, qty: 20)]
    var round = Round(home: stop == 0 ? actions : [], rival: stop == 1 ? actions : [])
    round.restock(home: [.food: 40], rival: [.food: 80])
    let ship = round.dock(at: stop)
    #expect(ship?.cargo == [.food: 20])
    #expect(ship?.state == .sailing)
}

@Test("scenario: an unload into a full port still waits")
func scenarioAnUnloadIntoAFullPortStillWaits() {
    var round = Round(home: [.unloadUpTo(good: .planks, qty: 20)], cargo: [.planks: 20])
    round.restock(home: [.planks: BuildingKind.port.storagePerGood ?? 0], rival: [:])
    let ship = round.dock(at: 0)
    #expect(ship?.state == .docked)
    #expect(ship?.dockedTicksWaited == 1)
    #expect(ship?.cargo == [.planks: 20])
}
