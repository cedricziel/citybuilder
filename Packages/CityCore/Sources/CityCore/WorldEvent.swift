import Foundation

/// Transient simulation-meaningful occurrences emitted by `World.tick()` and
/// surfaced through `TickResult.events`. Per spec `world-events`.
///
/// `WorldEvent` is deliberately NOT `Codable`: events are never persisted,
/// never serialized into the save format, and must not become a dependency
/// surface for any external consumer. Consumers (the audio layer, the CLI's
/// event-log dump) pattern-match against the cases directly.
public enum WorldEvent: Sendable {
    // MARK: Buildings & terrain (entity-scoped or tile-scoped)

    /// A new building was successfully placed at `anchor` on this tick.
    case buildingPlaced(building: EntityID, kind: BuildingKind, anchor: TileCoordinate)
    /// An existing building was demolished on this tick.
    case buildingDemolished(building: EntityID, kind: BuildingKind, anchor: TileCoordinate)
    /// A building's state flipped from `.constructing` to `.operational` on this tick.
    case constructionCompleted(building: EntityID, kind: BuildingKind, anchor: TileCoordinate)
    /// Materials were deducted from the island's goods buffers at
    /// placement time, satisfying the building's `materialCost`. The
    /// audio layer (eventually) plays a short tally cue on this event.
    /// Spec: `world-events` / Requirement: materialsDeducted event.
    case materialsDeducted(building: EntityID, cost: [Good: Int])
    /// A construction site was placed but the island's goods buffers
    /// could not fully cover its `materialCost`. The building enters
    /// `.constructing` + `.waitingForMaterials`. `missing` carries the
    /// per-good shortfall remaining after the partial deduction. Spec:
    /// `world-events` / `add-construction-stalls`.
    case constructionWaitingForMaterials(building: EntityID, missing: [Good: Int])
    /// A waiting construction site has had its last required good
    /// delivered: `materialsDelivered` now satisfies `materialCost`
    /// for every good. The building flips `constructionState` to
    /// `.actively` on this tick.
    case constructionStarted(building: EntityID)
    /// A forest tile was cleared (harvested by the player or consumed by a lumberjack).
    case forestHarvested(at: TileCoordinate)
    /// A forester turned an open grass tile into forest. Spec: `forestry`.
    case forestPlanted(at: TileCoordinate, forester: EntityID)
    /// A placement command was rejected. Emitted only if the command is dispatched
    /// without prior `canPlace` validation; the UI normally pre-filters these.
    case placementRejected(kind: BuildingKind, anchor: TileCoordinate)

    // MARK: Carriers

    /// A carrier was spawned by its producer this tick and started walking its path.
    case carrierDeparted(carrier: EntityID, from: TileCoordinate, good: Good)
    /// A carrier reached its destination tile this tick and deposited its cargo.
    case carrierArrived(carrier: EntityID, at: TileCoordinate, good: Good, amount: Int)

    // MARK: Production

    /// A producer completed one full production cycle this tick.
    case productionCycleCompleted(producer: EntityID, kind: BuildingKind)
    /// A producer transitioned from running to stalled this tick.
    case productionStalled(producer: EntityID, kind: BuildingKind)
    /// A producer transitioned from stalled to running this tick.
    case productionResumed(producer: EntityID, kind: BuildingKind)

    // MARK: Economy

    /// Taxes were collected this tick (tax-interval boundary).
    case taxesCollected(amount: Int64)
    /// Upkeep was deducted this tick (upkeep-interval boundary).
    case upkeepPaid(amount: Int64)
    /// The treasury went negative this tick after being non-negative on the prior tick.
    case bankruptcyWarning(deficitTicks: UInt64)
    /// The treasury returned to non-negative within the grace window.
    case bankruptcyResolved
    /// The bankruptcy grace expired this tick; the game is over.
    case gameOver

    // MARK: Calendar

    /// A new season began this tick. Spec: `calendar-and-events`.
    case seasonChanged(Season)
    /// A history event fired and applied this tick.
    case historyEvent(HistoryEvent)
    /// The city entered a new age. Spec: `historical-ages`.
    case ageAdvanced(Age)
    /// Every scenario goal is met. Spec: `difficulty-and-goals`.
    case scenarioWon
    /// A lose condition fired, or the game went bankrupt. Spec:
    /// `difficulty-and-goals` / Lose conditions.
    case scenarioLost(LossReason)

    // MARK: Age signatures

    /// A fuelled building's burn found too little fuel after a burn that
    /// succeeded. Spec: `age-signatures`.
    case fuelRanOut(building: EntityID, kind: BuildingKind)
    /// The monument completed its last project stage.
    case monumentCompleted(building: EntityID)
    /// A gallery commission was paid for and started.
    case commissionStarted(building: EntityID)
    /// A gallery commission ran out.
    case commissionEnded(building: EntityID)

    // MARK: Culture signatures

    /// A caravanserai's caravan sold `goods` for `revenue`. Spec:
    /// `culture-signatures` / Caravans sell at base price.
    case caravanSold(building: EntityID, goods: [Good: Int], revenue: Int64)

    // MARK: Rival towns

    /// A rival town entered a new age. Spec: `rival-towns` / Rival ages.
    case rivalAgeAdvanced(RivalID, Age)

    // MARK: Rival trade

    /// A player ship bought from or sold to a rival at its port: `quantity`
    /// units of `good` for `total`. Spec: `rival-trade` / Trading at a
    /// rival port.
    case tradeCompleted(rival: RivalID, good: Good, quantity: Int, total: Int64, direction: TradeDirection)

    // MARK: Town market

    /// The player bought or sold `quantity` units of `good` for `total` at
    /// the town market. Spec: `town-market` / Market trades are reported.
    case marketTraded(good: Good, quantity: Int, total: Int64, direction: TradeDirection)

    // MARK: Orders

    /// An order went on the board. Spec: `orders`.
    case orderOffered(order: OrderID, issuer: OrderIssuer)
    /// The player accepted an offer.
    case orderAccepted(order: OrderID)
    /// An accepted order was delivered in full and paid `reward`.
    case orderFulfilled(order: OrderID, reward: Int64)
    /// An accepted order missed its deadline or was abandoned.
    case orderFailed(order: OrderID)
    /// An offer was not accepted in time.
    case orderExpired(order: OrderID)

    // MARK: Seasonal events

    /// A hazard was warned on the first tick of the season before `onset`.
    /// Spec: `seasonal-events`.
    case seasonalEventWarned(event: SeasonalEvent, onset: Season)
    /// A seasonal event began.
    case seasonalEventStarted(event: SeasonalEvent)
    /// A seasonal event ended with what it cost the town.
    case seasonalEventEnded(event: SeasonalEvent, toll: SeasonalEventToll)
    /// A building caught fire. Spec: `seasonal-events` / Fire.
    case buildingCaughtFire(building: EntityID, kind: BuildingKind)
    /// A fire went out without the building burning down.
    case fireExtinguished(building: EntityID)
    /// A building burnt down and is now ruins of `kind`.
    case buildingBurntDown(building: EntityID, kind: BuildingKind)
    /// The player cleared ruins with Demolish.
    case ruinsCleared(building: EntityID)
    /// A demolition was refused. Spec: `buildings-and-construction` /
    /// Ruins block their plot until cleared.
    case demolitionRejected(building: EntityID, reason: DemolitionRejection)
    /// A resident left a house in a fever's district. Spec: `seasonal-events`
    /// / Fever holds a district back.
    case residentLeftWithFever(house: EntityID)

    // MARK: Island games. Spec: `platform-shells`

    /// The first citizens want the luxury, once per game; `World.luxuryWish` says what and where.
    case houseAskedForLuxury(house: EntityID)
    /// The first house to become merchants after a ship brought the luxury or its crop home from `from`.
    case shipThankedForLuxury(house: EntityID, from: IslandID)
    /// Three years have passed and no route has ever existed.
    case shipStillIdle(ship: EntityID)
    /// The first family to fall back because the luxury ran out, once per game; `World.luxurySupply` says why there is none.
    case familyLostLuxury(house: EntityID)
    /// A family of merchants fell back and `good` is nowhere to be had.
    case familyLostGood(house: EntityID, good: Good)
    /// A resident left a player's house because food ran short past its grace.
    case residentLeftHungry(house: EntityID)

    // MARK: Island settlement. Spec: `island-settlement`

    /// The settlers landed: the island is the player's, and its town center goes up.
    case settlersLanded(island: IslandID, townCenter: EntityID)
    /// The voyage is over without a landing and `refund` is back in the till:
    /// the player called them back, or they could not land.
    case settlersReturned(island: IslandID, refund: Int64, calledBack: Bool)
}

/// Why a demolition was refused.
public enum DemolitionRejection: Hashable, Sendable {
    /// Clearing ruins costs more than the treasury holds.
    case notEnoughMoney
}

/// Which way goods went in a trade, from the player's point of view.
public enum TradeDirection: Hashable, Sendable {
    case bought
    case sold
}

extension WorldEvent: Equatable {
    // swiftlint:disable:next cyclomatic_complexity function_body_length
    public static func == (lhs: WorldEvent, rhs: WorldEvent) -> Bool {
        switch (lhs, rhs) {
        case let (.buildingPlaced(lEntity, lKind, lAnchor), .buildingPlaced(rEntity, rKind, rAnchor)):
            return lEntity == rEntity && lKind == rKind && lAnchor == rAnchor
        case let (.buildingDemolished(lEntity, lKind, lAnchor), .buildingDemolished(rEntity, rKind, rAnchor)):
            return lEntity == rEntity && lKind == rKind && lAnchor == rAnchor
        case let (.constructionCompleted(lEntity, lKind, lAnchor), .constructionCompleted(rEntity, rKind, rAnchor)):
            return lEntity == rEntity && lKind == rKind && lAnchor == rAnchor
        case let (.materialsDeducted(lBuilding, lCost), .materialsDeducted(rBuilding, rCost)):
            return lBuilding == rBuilding && lCost == rCost
        case let (
            .constructionWaitingForMaterials(lBuilding, lMissing),
            .constructionWaitingForMaterials(rBuilding, rMissing)
        ):
            return lBuilding == rBuilding && lMissing == rMissing
        case let (.forestPlanted(lAt, lForester), .forestPlanted(rAt, rForester)):
            return lAt == rAt && lForester == rForester
        case let (.forestHarvested(lAt), .forestHarvested(rAt)):
            return lAt == rAt
        case let (.placementRejected(lKind, lAnchor), .placementRejected(rKind, rAnchor)):
            return lKind == rKind && lAnchor == rAnchor
        case let (.carrierDeparted(lEntity, lFrom, lGood), .carrierDeparted(rEntity, rFrom, rGood)):
            return lEntity == rEntity && lFrom == rFrom && lGood == rGood
        case let (.carrierArrived(lEntity, lAt, lGood, lAmount), .carrierArrived(rEntity, rAt, rGood, rAmount)):
            return lEntity == rEntity && lAt == rAt && lGood == rGood && lAmount == rAmount
        case let (.productionCycleCompleted(lEntity, lKind), .productionCycleCompleted(rEntity, rKind)),
             let (.productionStalled(lEntity, lKind), .productionStalled(rEntity, rKind)),
             let (.productionResumed(lEntity, lKind), .productionResumed(rEntity, rKind)),
             let (.fuelRanOut(lEntity, lKind), .fuelRanOut(rEntity, rKind)):
            return lEntity == rEntity && lKind == rKind
        case let (.taxesCollected(lAmount), .taxesCollected(rAmount)),
             let (.upkeepPaid(lAmount), .upkeepPaid(rAmount)):
            return lAmount == rAmount
        case let (.bankruptcyWarning(lTicks), .bankruptcyWarning(rTicks)):
            return lTicks == rTicks
        case (.bankruptcyResolved, .bankruptcyResolved), (.gameOver, .gameOver), (.scenarioWon, .scenarioWon):
            return true
        case let (.seasonChanged(lSeason), .seasonChanged(rSeason)):
            return lSeason == rSeason
        case let (.historyEvent(lEvent), .historyEvent(rEvent)):
            return lEvent == rEvent
        case let (.ageAdvanced(lAge), .ageAdvanced(rAge)):
            return lAge == rAge
        case let (.scenarioLost(lReason), .scenarioLost(rReason)):
            return lReason == rReason
        case let (.constructionStarted(lBuilding), .constructionStarted(rBuilding)),
             let (.monumentCompleted(lBuilding), .monumentCompleted(rBuilding)),
             let (.commissionStarted(lBuilding), .commissionStarted(rBuilding)),
             let (.commissionEnded(lBuilding), .commissionEnded(rBuilding)):
            return lBuilding == rBuilding
        case let (.caravanSold(lBuilding, lGoods, lRevenue), .caravanSold(rBuilding, rGoods, rRevenue)):
            return lBuilding == rBuilding && lGoods == rGoods && lRevenue == rRevenue
        case let (.rivalAgeAdvanced(lRival, lAge), .rivalAgeAdvanced(rRival, rAge)):
            return lRival == rRival && lAge == rAge
        case let (
            .tradeCompleted(lRival, lGood, lQuantity, lTotal, lDirection),
            .tradeCompleted(rRival, rGood, rQuantity, rTotal, rDirection)
        ):
            return lRival == rRival && lGood == rGood && lQuantity == rQuantity && lTotal == rTotal
                && lDirection == rDirection
        case let (.marketTraded(lGood, lQuantity, lTotal, lDirection), .marketTraded(rGood, rQuantity, rTotal, rDirection)):
            return (lGood, lQuantity, lTotal, lDirection) == (rGood, rQuantity, rTotal, rDirection)
        case let (.orderOffered(lOrder, lIssuer), .orderOffered(rOrder, rIssuer)):
            return lOrder == rOrder && lIssuer == rIssuer
        case let (.orderFulfilled(lOrder, lReward), .orderFulfilled(rOrder, rReward)):
            return lOrder == rOrder && lReward == rReward
        case let (.orderAccepted(lOrder), .orderAccepted(rOrder)),
             let (.orderFailed(lOrder), .orderFailed(rOrder)),
             let (.orderExpired(lOrder), .orderExpired(rOrder)):
            return lOrder == rOrder
        case let (.seasonalEventWarned(lEvent, lOnset), .seasonalEventWarned(rEvent, rOnset)):
            return lEvent == rEvent && lOnset == rOnset
        case let (.seasonalEventStarted(lEvent), .seasonalEventStarted(rEvent)):
            return lEvent == rEvent
        case let (.seasonalEventEnded(lEvent, lToll), .seasonalEventEnded(rEvent, rToll)):
            return lEvent == rEvent && lToll == rToll
        case let (.buildingCaughtFire(lBuilding, lKind), .buildingCaughtFire(rBuilding, rKind)),
             let (.buildingBurntDown(lBuilding, lKind), .buildingBurntDown(rBuilding, rKind)):
            return lBuilding == rBuilding && lKind == rKind
        case let (.fireExtinguished(lBuilding), .fireExtinguished(rBuilding)),
             let (.ruinsCleared(lBuilding), .ruinsCleared(rBuilding)):
            return lBuilding == rBuilding
        case let (.residentLeftWithFever(lHouse), .residentLeftWithFever(rHouse)),
             let (.houseAskedForLuxury(lHouse), .houseAskedForLuxury(rHouse)),
             let (.familyLostLuxury(lHouse), .familyLostLuxury(rHouse)),
             let (.residentLeftHungry(lHouse), .residentLeftHungry(rHouse)):
            return lHouse == rHouse
        case let (.familyLostGood(lHouse, lGood), .familyLostGood(rHouse, rGood)):
            return lHouse == rHouse && lGood == rGood
        case let (.settlersLanded(lIsland, lCenter), .settlersLanded(rIsland, rCenter)):
            return lIsland == rIsland && lCenter == rCenter
        case let (.settlersReturned(lIsland, lRefund, lCalled), .settlersReturned(rIsland, rRefund, rCalled)):
            return lIsland == rIsland && lRefund == rRefund && lCalled == rCalled
        case let (.shipThankedForLuxury(lHouse, lIsland), .shipThankedForLuxury(rHouse, rIsland)):
            return lHouse == rHouse && lIsland == rIsland
        case let (.shipStillIdle(lShip), .shipStillIdle(rShip)):
            return lShip == rShip
        case let (.demolitionRejected(lBuilding, lReason), .demolitionRejected(rBuilding, rReason)):
            return lBuilding == rBuilding && lReason == rReason
        default:
            return false
        }
    }
}

public extension WorldEvent {
    /// The primary `EntityID` this event involves, used as the primary key for
    /// stable event ordering inside a single tick (M3). Tile-only and
    /// economy-wide events return `nil`; they sort after entity-bearing events
    /// using `caseOrdinal` as the secondary key.
    var primaryEntityID: EntityID? {
        switch self {
        case let .buildingPlaced(building, _, _),
             let .buildingDemolished(building, _, _),
             let .constructionCompleted(building, _, _):
            return building
        case let .materialsDeducted(building, _),
             let .constructionWaitingForMaterials(building, _),
             let .constructionStarted(building):
            return building
        case let .carrierDeparted(carrier, _, _),
             let .carrierArrived(carrier, _, _, _):
            return carrier
        case let .productionCycleCompleted(producer, _),
             let .productionStalled(producer, _),
             let .productionResumed(producer, _):
            return producer
        case let .forestPlanted(_, building),
             let .fuelRanOut(building, _),
             let .monumentCompleted(building),
             let .commissionStarted(building),
             let .commissionEnded(building),
             let .caravanSold(building, _, _),
             let .buildingCaughtFire(building, _),
             let .fireExtinguished(building),
             let .buildingBurntDown(building, _),
             let .ruinsCleared(building),
             let .demolitionRejected(building, _),
             let .residentLeftWithFever(building),
             let .houseAskedForLuxury(building),
             let .shipThankedForLuxury(building, _),
             let .shipStillIdle(building),
             let .familyLostLuxury(building),
             let .familyLostGood(building, _),
             let .residentLeftHungry(building),
             let .settlersLanded(_, building):
            return building
        case .forestHarvested,
             .placementRejected,
             .taxesCollected,
             .upkeepPaid,
             .bankruptcyWarning,
             .bankruptcyResolved,
             .gameOver,
             .seasonChanged,
             .historyEvent,
             .ageAdvanced,
             .scenarioWon,
             .scenarioLost,
             .rivalAgeAdvanced,
             .tradeCompleted,
             .marketTraded,
             .orderOffered,
             .orderAccepted,
             .orderFulfilled,
             .orderFailed,
             .orderExpired,
             .seasonalEventWarned,
             .seasonalEventStarted,
             .seasonalEventEnded,
             .settlersReturned:
            return nil
        }
    }

    /// The `BuildingKind` payload exposed by an event's case, if any. Used
    /// by audio bindings to filter cues per building kind (e.g. only
    /// dispatch the sawmill loop when the event is for a sawmill). Events
    /// without a kind payload return nil.
    var buildingKind: BuildingKind? {
        switch self {
        case let .buildingPlaced(_, kind, _),
             let .buildingDemolished(_, kind, _),
             let .constructionCompleted(_, kind, _),
             let .productionCycleCompleted(_, kind),
             let .productionStalled(_, kind),
             let .productionResumed(_, kind),
             let .fuelRanOut(_, kind),
             let .buildingCaughtFire(_, kind),
             let .buildingBurntDown(_, kind):
            return kind
        case let .placementRejected(kind, _):
            return kind
        case .materialsDeducted,
             .constructionWaitingForMaterials,
             .constructionStarted,
             .forestHarvested,
             .forestPlanted,
             .carrierDeparted,
             .carrierArrived,
             .taxesCollected,
             .upkeepPaid,
             .bankruptcyWarning,
             .bankruptcyResolved,
             .gameOver,
             .seasonChanged,
             .historyEvent,
             .ageAdvanced,
             .scenarioWon,
             .scenarioLost,
             .monumentCompleted,
             .commissionStarted,
             .commissionEnded,
             .caravanSold,
             .rivalAgeAdvanced,
             .tradeCompleted,
             .marketTraded,
             .orderOffered,
             .orderAccepted,
             .orderFulfilled,
             .orderFailed,
             .orderExpired,
             .seasonalEventWarned,
             .seasonalEventStarted,
             .seasonalEventEnded,
             .fireExtinguished,
             .ruinsCleared,
             .demolitionRejected,
             .residentLeftWithFever,
             .houseAskedForLuxury,
             .shipThankedForLuxury,
             .shipStillIdle,
             .familyLostLuxury,
             .familyLostGood,
             .residentLeftHungry,
             .settlersLanded,
             .settlersReturned:
            return nil
        }
    }

    /// Stable case ordinal used as the secondary sort key for events that share
    /// (or lack) a primary entity. Hand-maintained next to the enum so that
    /// reordering cases above does not silently change the wire order of the
    /// event log.
    var caseOrdinal: Int {
        switch self {
        case .buildingPlaced: return 0
        case .buildingDemolished: return 1
        case .constructionCompleted: return 2
        case .materialsDeducted: return 3
        case .constructionWaitingForMaterials: return 4
        case .constructionStarted: return 5
        case .forestHarvested: return 6
        case .placementRejected: return 7
        case .carrierDeparted: return 8
        case .carrierArrived: return 9
        case .productionCycleCompleted: return 10
        case .productionStalled: return 11
        case .productionResumed: return 12
        case .taxesCollected: return 13
        case .upkeepPaid: return 14
        case .bankruptcyWarning: return 15
        case .bankruptcyResolved: return 16
        case .gameOver: return 17
        case .seasonChanged: return 18
        case .historyEvent: return 19
        case .ageAdvanced: return 20
        case .scenarioWon: return 21
        case .fuelRanOut: return 22
        case .monumentCompleted: return 23
        case .commissionStarted: return 24
        case .commissionEnded: return 25
        case .caravanSold: return 26
        case .rivalAgeAdvanced: return 27
        case .tradeCompleted: return 28
        case .forestPlanted: return 29
        case .marketTraded: return 30
        case .orderOffered: return 31
        case .orderAccepted: return 32
        case .orderFulfilled: return 33
        case .orderFailed: return 34
        case .orderExpired: return 35
        case .seasonalEventWarned: return 36
        case .seasonalEventStarted: return 37
        case .seasonalEventEnded: return 38
        case .buildingCaughtFire: return 39
        case .fireExtinguished: return 40
        case .buildingBurntDown: return 41
        case .ruinsCleared: return 42
        case .demolitionRejected: return 43
        case .scenarioLost: return 44
        case .residentLeftWithFever: return 45
        case .houseAskedForLuxury: return 46
        case .shipThankedForLuxury: return 47
        case .shipStillIdle: return 48
        case .familyLostLuxury: return 49
        case .residentLeftHungry: return 50
        case .settlersLanded: return 51
        case .settlersReturned: return 52
        case .familyLostGood: return 53
        }
    }
}
