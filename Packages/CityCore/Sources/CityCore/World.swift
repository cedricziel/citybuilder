import Foundation

/// The full simulation state. Codable end-to-end so saves are snapshots
/// (design D6 + spec `simulation-core`).
///
/// M1 STUB: many properties exist but contain placeholder values until the
/// tests-first cycle drives real implementations. Methods that have not
/// been implemented yet trap with `fatalError`; behavior under test will
/// surface as expectation failures rather than crashes only once methods
/// return values.
public struct World: Codable, Sendable, Equatable {
    /// ---- identity --------------------------------------------------
    public let seed: UInt64

    // ---- time ------------------------------------------------------
    public internal(set) var tickCount: UInt64
    public internal(set) var simulatedTime: SimulationDuration

    /// ---- RNG -------------------------------------------------------
    public internal(set) var rng: DeterministicRNG

    // ---- map -------------------------------------------------------
    public let mapWidth: Int
    public let mapHeight: Int
    /// Row-major terrain grid of length mapWidth * mapHeight.
    public internal(set) var terrainGrid: [TerrainType]
    /// Named topology chosen at new-game creation. Persisted with
    /// the world; loaded saves restore the original choice.
    public internal(set) var layout: WorldLayout = .singleIsland
    /// Derived island metadata — one entry per maximal connected
    /// component of non-water buildable tiles. Recomputed only when
    /// terrain changes; serialized so `IslandID` values stay stable
    /// across save/load.
    public internal(set) var islands: [Island] = []
    /// Set for an island game only, so no other save carries the key and a
    /// save without it decodes to nil (see `IslandGame.swift`).
    public internal(set) var islandGame: IslandGame?
    /// When each good was last said to have cost a family its standing, by the
    /// good's name; nil while nothing was said, as in an older save.
    public internal(set) var toldShortages: [String: UInt64]?

    /// Coordinates currently claimed by a building footprint. Buildings are
    /// modeled as opaque entity IDs for M1; full catalog arrives in M3.
    public internal(set) var occupiedTiles: [TileCoordinate: EntityID]
    /// Trees, paving and the other pretty pieces; nil while there is none, so
    /// that a town without them is saved as before. Spec: `decorations`.
    public internal(set) var decorations: DecorationLayer?
    /// Buildings keyed by EntityID. Construction state lives here.
    public internal(set) var buildings: [EntityID: Building] = [:]
    /// Per-building stockpiles. Warehouses, producers, and consumers all
    /// participate via the same Stockpile type.
    public internal(set) var stockpiles: [EntityID: Stockpile] = [:]
    /// Per-producer production progress.
    public internal(set) var productions: [EntityID: ProductionProgress] = [:]
    /// Per-house population state.
    public internal(set) var populations: [EntityID: HousePopulation] = [:]
    /// In-flight carriers keyed by ID.
    public internal(set) var carriers: [EntityID: Carrier] = [:]
    /// Market porters out, in entity order. Saves without them decode none
    /// (see the `KeyedDecodingContainer` overload in `World+Porters.swift`).
    public internal(set) var porters: [Porter] = []
    /// Counter for carrier in-flight count per producer.
    public internal(set) var carrierCountByProducer: [EntityID: Int] = [:]
    /// Sea entities. Continuous-position, integrated each tick by the
    /// `tickShips` system (spec `sea-transport`).
    public internal(set) var ships: [EntityID: Ship] = [:]
    /// Persistent route entities. Outlive ships — a route remains in
    /// the world after every assigned ship is destroyed and can be
    /// re-assigned later.
    public internal(set) var routes: [EntityID: Route] = [:]
    /// Connectivity graph over road tiles. Updated incrementally by
    /// place(.road) and demolish on road tiles.
    public internal(set) var roadGraph: RoadGraph = .init()
    /// Next entity ID to allocate. Auto-increments deterministically as
    /// buildings are placed.
    public internal(set) var nextEntityRaw: UInt32 = 1

    /// ---- undo ------------------------------------------------------
    var undoJournal = UndoJournal()

    /// ---- pending player commands ----------------------------------
    public internal(set) var pendingCommands: [Command]

    /// ---- research --------------------------------------------------
    /// Fixtures and migrated saves have everything; `newGame` resets it.
    public internal(set) var research: ResearchState = .everything

    /// ---- calendar --------------------------------------------------
    /// Spec: `calendar-and-events`. Inactive by default so fixtures keep
    /// their meaning; `newGame` and the v5 migration turn it on.
    public internal(set) var calendar: CalendarState = .inactive

    /// Spec: `cultures` / The world has a culture.
    public internal(set) var culture: Culture = .northernEuropean

    /// Spec: `historical-ages` / The world is in an age.
    public internal(set) var age: Age = .medieval

    /// Spec: `difficulty-and-goals`. Normal by default so fixtures keep
    /// today's numbers; sandboxes have no goals.
    public internal(set) var difficulty: Difficulty = .normal
    public internal(set) var goals: [GoalState] = []
    public internal(set) var scenarioWon: Bool = false
    /// Spec: `difficulty-and-goals` / Lose conditions.
    public internal(set) var loseConditions: [LoseConditionState] = []
    public internal(set) var scenarioLoss: LossReason?
    public internal(set) var goalCounters = GoalCounters()
    /// Spec: `campaigns` / Chapter setup. Saves without it decode no
    /// chapter (see `ChapterSetup.swift`).
    public internal(set) var chapterRules = ChapterRules()

    /// Spec: `rival-towns`. Sorted by ID; empty outside archipelago games.
    public internal(set) var rivals: [RivalTown] = []

    /// ---- economy ---------------------------------------------------
    public internal(set) var economy: Economy = .init()
    /// Units traded at the town market this season. Spec: `town-market`
    /// / Seasonal limits reset and persist. Saves without it decode an
    /// empty ledger (see the `KeyedDecodingContainer` overload in
    /// `TownMarket.swift`).
    public internal(set) var market: MarketLedger = .init()
    /// The player's last 40 seasons. Spec: `statistics`. Saves without it
    /// decode an empty history (see the `KeyedDecodingContainer` overload
    /// in `Statistics.swift`).
    public internal(set) var statistics: StatisticsHistory = .init()
    /// Timed requests from the crown and rivals, with favour. Spec: `orders`.
    /// Saves without it decode an empty state (see `Orders.swift`).
    public internal(set) var orders: OrdersState = .init()
    /// Fire, blight, fever and festival. Spec: `seasonal-events`. Saves
    /// without it decode with events off (see `SeasonalEvents.swift`).
    public internal(set) var seasonalEvents: SeasonalEventsState = .init()

    /// ---- view state (persisted with the save) ---------------------
    public var camera: Camera

    /// Virtual material credits granted by test fixtures so paid
    /// placements succeed without bootstrapping a producer chain.
    /// Never set outside tests; persists through Codable so existing
    /// save formats stay compatible (default empty).
    public internal(set) var testMaterialCredits: [Good: Int] = [:]

    /// Tick metrics are observability output, not part of the deterministic
    /// world state. They are returned by `tick()` rather than stored on
    /// World so two simulations with identical inputs remain Equatable
    /// regardless of wall-clock noise.
    public struct TickMetrics: Sendable, Equatable {
        public let wallClockNanoseconds: UInt64
        public init(wallClockNanoseconds: UInt64) {
            self.wallClockNanoseconds = wallClockNanoseconds
        }
    }

    /// Aggregate return value of `tick()`: the existing wall-clock metrics
    /// plus a transient `[WorldEvent]` produced during the tick. Events are
    /// not Codable and are not persisted; they exist only for the lifetime
    /// of the returned `TickResult` so downstream layers (audio, analytics)
    /// can react to what happened. Per spec `world-events`.
    public struct TickResult: Sendable, Equatable {
        public let metrics: TickMetrics
        public let events: [WorldEvent]
        public init(metrics: TickMetrics, events: [WorldEvent]) {
            self.metrics = metrics
            self.events = events
        }
    }

    /// ---- construction ---------------------------------------------
    public init(seed: UInt64) {
        self.init(seed: seed, mapWidth: 0, mapHeight: 0, terrainGrid: [])
    }

    init(seed: UInt64, mapWidth: Int, mapHeight: Int, terrainGrid: [TerrainType]) {
        precondition(terrainGrid.count == mapWidth * mapHeight, "terrainGrid size must equal width × height")
        self.seed = seed
        self.tickCount = 0
        self.simulatedTime = .zero
        self.rng = DeterministicRNG(seed: seed)
        self.mapWidth = mapWidth
        self.mapHeight = mapHeight
        self.terrainGrid = terrainGrid
        self.occupiedTiles = [:]
        self.pendingCommands = []
        self.camera = Camera(
            centerX: Double(mapWidth) / 2,
            centerY: Double(mapHeight) / 2,
            zoom: 1.0
        )
    }

    /// ---- terrain queries ------------------------------------------
    public func contains(_ coord: TileCoordinate) -> Bool {
        coord.x >= 0 && coord.x < mapWidth && coord.y >= 0 && coord.y < mapHeight
    }

    public func terrain(at coord: TileCoordinate) -> TerrainType? {
        guard contains(coord) else { return nil }
        return terrainGrid[coord.y * mapWidth + coord.x]
    }

    /// Returns the `IslandID` of the island whose buildable tiles
    /// contain `coord`, or `nil` for water tiles outside any island.
    public func islandID(at coord: TileCoordinate) -> IslandID? {
        guard contains(coord) else { return nil }
        return tileToIslandMap()[coord]
    }

    public func canPlace(_ kind: BuildingKind, at anchor: TileCoordinate, for owner: Owner = .player) -> PlacementResult {
        let tileToIsland = tileToIslandMap()
        let rejection = siteRejection(kind, at: anchor, for: owner, tileToIsland: tileToIsland)
            ?? materialRejection(kind, at: anchor, for: owner, tileToIsland: tileToIsland)
        return rejection.map { .rejected($0) } ?? .allowed
    }

    /// Classifies a candidate building's footprint into land-face and
    /// sea-face tiles at placement time. Order-preserving (footprint
    /// tile iteration order) so the result is deterministic.
    func classifyFootprint(
        kind: BuildingKind, anchor: TileCoordinate
    ) -> (land: [TileCoordinate], sea: [TileCoordinate]) {
        let spec = BuildingCatalog.spec(for: kind)
        var land: [TileCoordinate] = []
        var sea: [TileCoordinate] = []
        for tile in spec.footprint.tiles(anchor: anchor) {
            let terrainHere = terrain(at: tile) ?? .water
            if terrainHere == .water {
                sea.append(tile)
            } else {
                land.append(tile)
            }
        }
        return (land, sea)
    }

    /// ---- command queue --------------------------------------------
    /// A command of the player's waits for the next tick; rivals queue theirs at the end of one.
    public var hasPlayerCommandPending: Bool {
        pendingCommands.contains { !$0.isRivalTurn }
    }

    public mutating func enqueue(_ command: Command) {
        pendingCommands.append(command)
    }

    /// Advances the simulation by one fixed tick (100 ms). Drains the
    /// pending-command queue at the boundary, applies each command, then
    /// returns observability metrics (wall-clock elapsed nanoseconds) so
    /// render layers and CI perf gates can observe per-tick cost without
    /// polluting the deterministic world state.
    @discardableResult
    public mutating func tick() -> TickResult {
        let startNanos = currentMonotonicNanoseconds()

        // Per-tick event scratch buffer. Local — not stored on World, per
        // `world-events` spec ("Events not in World"). Each system threads
        // it through via `inout` and appends emissions as side effects.
        var events: [WorldEvent] = []

        let drained = pendingCommands
        pendingCommands.removeAll(keepingCapacity: true)
        for command in drained where !economy.gameOver || command.isRivalTurn {
            apply(command, events: &events)
        }
        tickCount &+= 1
        simulatedTime += .tick
        advanceBuildings(events: &events)
        runSignatureSystem(events: &events)
        // Signature state only changes in commands and the signature
        // system, so production and population share one source list.
        let signatureSources = activeSignatureSources()
        runProductionSystem(signatureSources: signatureSources, events: &events)
        runForestrySystem(events: &events)
        // Hubs serve houses by road, and buildings and roads hold still
        // until the next tick's commands, so carriers and houses share one.
        let service = hubService()
        runCarrierSystem(service: service, events: &events)
        runShipSystem(events: &events)
        runSettlementSystem(events: &events)
        let festive = festivalHouses(service: service)
        runPopulationSystem(signatureSources: signatureSources, service: service, festive: festive, events: &events)
        runResearchSystem(signatureSources: signatureSources, events: &events)
        runCalendarSystem(events: &events)
        runIdleShipReminder(events: &events)
        runSeasonalEventSystem(events: &events)
        runOrderSystem(answered: drained.contains(where: \.answersOrder), events: &events)
        runGoalSystem(events: &events)
        runRivalSystem(events: &events)
        // A festival held this tick already pays its bonus.
        let taxed = festive.isEmpty ? festivalHouses(service: service) : festive
        runEconomySystem(signatureSources: signatureSources, festive: taxed, events: &events)
        runScenarioRecords(events: &events)
        runStatisticsSystem(events: events)
        expireUndoOffer(events: events)

        let endNanos = currentMonotonicNanoseconds()
        let elapsed = endNanos > startNanos ? endNanos - startNanos : 0
        return TickResult(
            metrics: TickMetrics(wallClockNanoseconds: elapsed),
            // Stable sort guarantees byte-identical event sequences across
            // replays regardless of `Dictionary` iteration order in systems.
            events: events.stablySortedForEmission()
        )
    }

    private mutating func advanceBuildings(events: inout [WorldEvent]) {
        for (id, building) in buildings where building.state == .constructing {
            var updated = building
            // A save can hold a site waiting for materials its kind no
            // longer costs (`add-forestry` Migration Plan).
            if building.constructionState == .waitingForMaterials, building.hasAllMaterials {
                updated.constructionState = .actively
                events.append(.constructionStarted(building: id))
            }
            // Spec `add-construction-stalls` / "Waiting building does
            // not advance ticksSincePlacement". Construction time only
            // accrues while the substate is `.actively`.
            guard updated.constructionState == .actively else { continue }
            updated.ticksSincePlacement &+= 1
            if updated.ticksSincePlacement >= building.buildDurationTicks {
                updated.state = .operational
                events.append(.constructionCompleted(
                    building: id,
                    kind: building.kind,
                    anchor: building.anchor
                ))
            }
            buildings[id] = updated
        }
    }

    /// Monotonic clock reading in nanoseconds. Built on `DispatchTime` so it
    /// works identically on Apple platforms and Linux (Dispatch is part of
    /// swift-corelibs-libdispatch). Not affected by wall-clock adjustments.
    private func currentMonotonicNanoseconds() -> UInt64 {
        DispatchTime.now().uptimeNanoseconds
    }

    mutating func applyRouteCommand(_ command: Command) {
        switch command {
        case let .createRoute(waypoints, manifest, speed):
            applyCreateRoute(waypoints: waypoints, manifest: manifest, speed: speed)
        case let .editRoute(id, waypoints, manifest):
            applyEditRoute(id: id, waypoints: waypoints, manifest: manifest)
        case let .deleteRoute(id):
            applyDeleteRoute(id: id)
        case let .assignShipToRoute(shipID, routeID):
            applyAssignShipToRoute(shipID: shipID, routeID: routeID)
        case let .unassignShip(shipID):
            applyUnassignShip(shipID: shipID)
        case let .setRoutePaused(id, paused):
            applySetRoutePaused(id: id, paused: paused)
        default:
            return
        }
    }

    mutating func applyDemolish(anchor: TileCoordinate, events: inout [WorldEvent]) {
        // Only the player demolishes, and never a rival's building.
        guard let id = occupiedTiles[anchor],
              let building = buildings[id],
              building.owner == .player
        else { return }
        // Anchor lookup uses the literal tile — but multi-tile buildings
        // resolve via the building's recorded anchor.
        guard payToClear(building, events: &events) else { return }
        credit(Self.demolitionRefund(for: building), to: .player)
        remove(building)
        undoJournal.close()
        // Port demolition: any route whose waypoints reference this
        // port transitions to `.broken(unknownPort)`, and every ship
        // currently assigned to such a route flips to `.returning`.
        // Spec: `port-and-shipyard` / Port and shipyard demolition.
        if building.kind == .port {
            for (routeID, route) in routes {
                let referencesPort = route.waypoints.contains { waypoint in
                    if case let .port(portID) = waypoint { return portID == id }
                    return false
                }
                guard referencesPort else { continue }
                routes[routeID]?.state = .broken(reason: .unknownPort(portID: id))
            }
            // Ships on a route that is now broken, or gone, head home.
            for (shipID, ship) in ships {
                guard let routeID = ship.routeID else { continue }
                if let state = routes[routeID]?.state, !state.isBroken { continue }
                ships[shipID]?.turnBack()
            }
        }
        events.append(.buildingDemolished(building: id, kind: building.kind, anchor: building.anchor))
    }

    /// Takes `building` off the map: its tiles, its stock, its road.
    mutating func remove(_ building: Building) {
        for tile in building.footprint.tiles(anchor: building.anchor) {
            occupiedTiles.removeValue(forKey: tile)
        }
        buildings.removeValue(forKey: building.id)
        stockpiles.removeValue(forKey: building.id)
        if building.kind == .road {
            roadGraph.removeRoad(at: building.anchor)
        }
    }
}

extension Command {
    var isRivalTurn: Bool {
        switch self {
        case .rivalPlace, .rivalMarketBuy, .rivalMarketSell: true
        default: false
        }
    }

    var answersOrder: Bool {
        switch self {
        case .acceptOrder, .declineOrder, .abandonOrder: true
        default: false
        }
    }
}
