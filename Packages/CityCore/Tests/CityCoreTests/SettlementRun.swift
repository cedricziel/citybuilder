import Foundation
@testable import CityCore

/// The two towns of the settlement sweep (`settle-a-new-island` D9).
enum SweepTown: String, CaseIterable {
    /// Three houses of citizens, hops by ship, one hut on a new island.
    case small
    /// The island game's careful mid-game town, three huts on a new island.
    case growing

    /// The small town sails once its three houses ask.
    var sailsFromHouses: Int {
        self == .small ? 3 : PlayerBot.midGameHouses
    }

    var huts: Int {
        self == .small ? 1 : 3
    }
}

/// How many islands the scripted player settles.
enum SweepArm: String, CaseIterable {
    /// A first island and, when it can pay, a second.
    case settles
    /// The first island only: goal 2's town.
    case one
    /// Never sends anybody.
    case twin

    var maxIslands: Int {
        switch self {
        case .settles: 2
        case .one: 1
        case .twin: 0
        }
    }
}

/// One hour of an island game with islands to settle, played by the scripted
/// player.
struct SettlementRun {
    let town: SweepTown
    let seed: UInt64
    let difficulty: Difficulty
    let events: Bool
    let arm: SweepArm

    /// Ticks at which settlers were sent, what that cost, and when they landed.
    private(set) var purchases: [Int] = []
    private(set) var paid: [Int64] = []
    private(set) var landings: [Int] = []
    private(set) var failedVoyages = 0
    private(set) var firstWood: Int?
    private(set) var woodHome = 0
    private(set) var woodSales: Int64 = 0
    /// Wood sold in the twenty minutes after the first of it came home.
    private(set) var earlyWoodSales: Int64 = 0
    private(set) var lowestTill = Int64.max
    /// The lowest till in the ten minutes after any payment.
    private(set) var lowestAfterPaying = Int64.max
    private(set) var renaissance: Int?
    private(set) var forty: Int?
    private(set) var money: Int64 = 0
    private(set) var residents = 0
    private(set) var islandHuts = 0
    /// Home routes from a port on a settled island at the end.
    private(set) var woodRoutes = 0
    private(set) var isBankrupt = false

    static let hour = 36000
    private static let turn = 50
    private static let minute = 600

    init(town: SweepTown, seed: UInt64, difficulty: Difficulty, events: Bool, arm: SweepArm) {
        self.town = town
        self.seed = seed
        self.difficulty = difficulty
        self.events = events
        self.arm = arm
        var world = World.newGame(
            layout: .archipelago, seed: seed, difficulty: difficulty, seasonalEvents: events,
            islandGame: true, islandsToSettle: true
        )
        guard var kit = IslandKit(world, plan: .sails, sailsFromHouses: town.sailsFromHouses) else { return }
        var bot = PlayerBot(
            center: kit.home, tradesAtMarket: true, firstSteps: PlayerBot.guideSteps, midGame: .careful, luxury: .sails,
            staysSmall: town == .small
        )
        var settling = arm == .twin ? nil : SettlementKit(home: kit.home, huts: town.huts, maxIslands: arm.maxIslands)
        var eventsKit = events ? EventsKit() : nil
        if town == .growing { kit.keepMineSite(for: bot, in: &world) }
        play(&world) { world in
            eventsKit?.takeTurn(&world)
            settling?.takeTurn(&world)
            if kit.takeTurn(&world) { bot.takeTurn(&world) }
        }
    }

    private mutating func play(_ world: inout World, turn: (inout World) -> Void) {
        var voyage: EntityID?
        var cargo: [EntityID: Int] = [:]
        var islandPorts: Set<EntityID> = []
        for tick in 1 ... Self.hour {
            if tick.isMultiple(of: Self.turn) {
                turn(&world)
                islandPorts = settledPorts(in: world)
                note(world, tick: tick)
            }
            let results = world.tick().events
            if let sailing = world.settlerVoyage, sailing.shipID != voyage {
                voyage = sailing.shipID
                purchases.append(tick)
                paid.append(sailing.paid)
            }
            for event in results {
                switch event {
                case .settlersLanded: landings.append(tick)
                case .settlersReturned: failedVoyages += 1
                case let .marketTraded(.wood, _, total, .sold):
                    woodSales += total
                    if let firstWood, tick <= firstWood + 20 * Self.minute { earlyWoodSales += total }
                default: break
                }
            }
            if !islandPorts.isEmpty { countWood(in: world, tick: tick, from: islandPorts, cargo: &cargo) }
            lowestTill = min(lowestTill, world.economy.balance)
            if let last = purchases.last, tick <= last + 10 * Self.minute {
                lowestAfterPaying = min(lowestAfterPaying, world.economy.balance)
            }
            isBankrupt = world.economy.gameOver
            if isBankrupt { break }
        }
        money = world.economy.balance
        residents = world.population(of: .player)
        woodRoutes = settledPorts(in: world).count { world.homeRoute(from: $0) != nil }
        let map = world.tileToIslandMap()
        let settled = settledIslands(in: world)
        islandHuts = world.buildings.values.count {
            $0.kind == .lumberjackHut && world.islandFor(building: $0, tileToIsland: map).map(settled.contains) == true
        }
    }

    private func settledIslands(in world: World) -> Set<IslandID> {
        Set(world.islandsToSettle.filter(\.isSettled).map(\.islandID))
    }

    private func settledPorts(in world: World) -> Set<EntityID> {
        let settled = settledIslands(in: world)
        guard !settled.isEmpty else { return [] }
        let map = world.tileToIslandMap()
        return Set(world.buildings.values.filter {
            $0.kind == .port && world.islandFor(building: $0, tileToIsland: map).map(settled.contains) == true
        }.map(\.id))
    }

    /// Wood counts as home when it leaves the hold of a ship on a route from
    /// a settled island's port.
    private mutating func countWood(in world: World, tick: Int, from ports: Set<EntityID>, cargo: inout [EntityID: Int]) {
        for (id, ship) in world.ships {
            guard let route = ship.routeID.flatMap({ world.routes[$0] }), route.isHomeRoute,
                  case let .port(loading)? = route.waypoints.first, ports.contains(loading)
            else { continue }
            let held = ship.cargo[.wood] ?? 0
            let unloaded = cargo[id, default: 0] - held
            if unloaded > 0 {
                woodHome += unloaded
                firstWood = firstWood ?? tick
            }
            cargo[id] = held
        }
    }

    private mutating func note(_ world: World, tick: Int) {
        guard world.age >= .renaissance else { return }
        renaissance = renaissance ?? tick
        if forty == nil, world.residents(atLeast: .merchants) >= 40 { forty = tick }
    }

    /// One line for the sweep's report, times in minutes of play at 1×.
    var line: String {
        func minute(_ tick: Int?) -> String {
            tick.map { String(format: "%.1f", Double($0) / Double(Self.minute)) } ?? "-"
        }
        func minutes(_ ticks: [Int]) -> String {
            ticks.isEmpty ? "-" : ticks.map { minute($0) }.joined(separator: ",")
        }
        func till(_ value: Int64) -> String {
            value == .max ? "-" : String(value)
        }
        let fields: [(String, String)] = [
            ("town", town.rawValue), ("difficulty", difficulty.rawValue), ("seed", "\(seed)"),
            ("events", events ? "1" : "0"), ("arm", arm.rawValue),
            ("price", "\(IslandStartCatalog.settlePrice)"), ("step", "\(IslandStartCatalog.settlePriceStep)"),
            ("reserve", "\(IslandStartCatalog.settleReserve)"),
            ("bought", minutes(purchases)), ("paid", paid.map(String.init).joined(separator: ",")),
            ("landed", minutes(landings)), ("failed", "\(failedVoyages)"), ("huts", "\(islandHuts)"), ("routes", "\(woodRoutes)"),
            ("firstWood", minute(firstWood)), ("wood", "\(woodHome)"),
            ("woodSales", "\(woodSales)"), ("earlyWoodSales", "\(earlyWoodSales)"),
            ("lowest", till(lowestTill)), ("lowestAfterPaying", till(lowestAfterPaying)),
            ("renaissance", minute(renaissance)), ("forty", minute(forty)),
            ("money", "\(money)"), ("residents", "\(residents)"), ("bankrupt", "\(isBankrupt)")
        ]
        return "SETTLE_SWEEP " + fields.map { "\($0.0)=\($0.1)" }.joined(separator: " ")
    }
}
