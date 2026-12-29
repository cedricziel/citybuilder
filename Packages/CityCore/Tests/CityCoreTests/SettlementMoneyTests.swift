import Foundation
import Testing
@testable import CityCore

/// What happened to the till besides the islands, and how often each way a
/// voyage can go was taken.
private struct Ledger {
    var expected: Int64
    var landings = 0
    var recalls = 0
    var failedLandings = 0
    var refusals = 0
    var savesAtSea = 0
}

/// What the island after `settled` others costs.
private func price(after settled: Int) -> Int64 {
    10000 + 5000 * Int64(settled)
}

/// One game of random orders, checked against its own books after every tick.
private struct Play {
    let seed: UInt64
    var rng: DeterministicRNG
    var world: World
    var ledger: Ledger
    var blocked: TileCoordinate?

    init(seed: UInt64) {
        self.seed = seed
        rng = DeterministicRNG(seed: seed)
        world = SettlingSea.world(money: Int64(rng.next() % 40000))
        ledger = Ledger(expected: world.economy.balance)
    }

    mutating func roll(_ sides: UInt64) -> UInt64 {
        rng.next() % sides
    }

    mutating func tick() {
        for event in world.testRun(ticks: 1) {
            switch event {
            case let .taxesCollected(amount): ledger.expected += amount
            case let .upkeepPaid(amount): ledger.expected -= amount
            case .settlersLanded: ledger.landings += 1
            case let .settlersReturned(_, _, calledBack):
                if calledBack { ledger.recalls += 1 } else { ledger.failedLandings += 1 }
            default: break
            }
        }
        // Only the islands that are settled, or being sailed to, have been paid for.
        let settled = world.islandsToSettle.count(where: \.isSettled)
        let paid = (0 ..< settled).reduce(Int64(0)) { $0 + price(after: $1) }
        let atSea = world.settlerVoyage == nil ? 0 : price(after: settled)
        #expect(world.economy.balance == ledger.expected - paid - atSea, "seed \(seed), tick \(world.tickCount)")
    }

    /// Orders take effect with the next tick, which some share with the order after.
    mutating func order(_ command: Command) {
        world.enqueue(command)
        if roll(4) != 0 { tick() }
    }

    mutating func step() throws {
        switch roll(10) {
        case 0, 1, 2:
            let island = roll(5) == 0 ? IslandID(roll(5)) : world.settlementOffer?.islandID ?? SettlingSea.near
            if world.settlementRefusal(of: island) != nil { ledger.refusals += 1 }
            order(.settleIsland(island))
        case 3:
            order(.recallSettlers)
        case 4:
            if world.settlerVoyage != nil { ledger.savesAtSea += 1 }
            world = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(world.settledForSave()))
        case 5:
            // Money from elsewhere, kept out of the sum it is checked against.
            let amount = Int64(roll(20000))
            world.economy.credit(amount)
            ledger.expected += amount
        case 6:
            let amount = min(max(world.economy.balance, 0), Int64(roll(11000)))
            world.economy.deduct(amount)
            ledger.expected -= amount
        case 7:
            toggleBlock()
        default:
            for _ in 0 ..< roll(30) + 1 {
                tick()
            }
        }
    }

    /// Puts something on the next island's town center site, or takes it away.
    mutating func toggleBlock() {
        if let tile = blocked {
            world.occupiedTiles[tile] = nil
            blocked = nil
        } else if let next = world.islandsToSettle.first(where: { !$0.isSettled }) {
            world.occupiedTiles[next.townCenterSite] = EntityID(raw: 999)
            blocked = next.townCenterSite
        }
    }
}

private func play(_ seed: UInt64) throws -> Ledger {
    var game = Play(seed: seed)
    for _ in 0 ..< 40 {
        try game.step()
    }
    for _ in 0 ..< 200 where game.world.settlerVoyage != nil {
        game.tick()
    }
    #expect(game.world.settlerVoyage == nil, "seed \(seed)")
    return game.ledger
}

/// Spec: `island-settlement` / Nothing is lost before the landing, and task 3.3.
@Test("the till changes only by the price of islands that were settled")
func theTillChangesOnlyByThePriceOfSettledIslands() throws {
    let ledgers = try (0 ..< 200).map { try play($0) }
    // The orders really take every way a voyage can go.
    #expect(ledgers.reduce(0) { $0 + $1.landings } > 100)
    #expect(ledgers.reduce(0) { $0 + $1.recalls } > 50)
    #expect(ledgers.reduce(0) { $0 + $1.failedLandings } > 20)
    #expect(ledgers.reduce(0) { $0 + $1.refusals } > 100)
    #expect(ledgers.reduce(0) { $0 + $1.savesAtSea } > 50)
}
