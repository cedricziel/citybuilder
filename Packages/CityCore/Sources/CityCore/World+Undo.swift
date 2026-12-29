import Foundation

/// The player's last placement step, while it can still be taken back.
/// Spec: `buildings-and-construction` / Undoing the last placement.
public struct UndoOffer: Equatable, Sendable {
    public struct Placement: Equatable, Sendable {
        public let building: EntityID
        public let kind: BuildingKind
        public let anchor: TileCoordinate
        public let paid: Int64
        /// What each store gave for it.
        public let materials: [EntityID: [Good: Int]]
        /// `materialsDelivered` as placed; a later delivery changes it.
        let delivered: [Good: Int]
    }

    /// The pieces one `decorate` command put down.
    public struct Row: Equatable, Sendable {
        public let kind: DecorationKind
        public let anchors: [TileCoordinate]
        public let paid: Int64

        var pieces: [DecorationLayer.Piece] {
            anchors.map { DecorationLayer.Piece(kind: kind, anchor: $0) }
        }
    }

    /// Ticks the offer holds: ten seconds at 3×. The countdown the player
    /// sees is the shell's.
    public static let windowTicks: UInt64 = 300

    /// Names the step in `Command.undoPlacement`.
    public let step: UInt32
    public internal(set) var placements: [Placement]
    /// The tick of the step's latest placement.
    public internal(set) var placedAtTick: UInt64
    /// Set for a step of decorations, which has no placements.
    public internal(set) var row: Row?

    public var refund: Int64 {
        placements.reduce(row?.paid ?? 0) { $0 + $1.paid }
    }
}

/// The undo state of a game in play. Saves leave it out, so a build that
/// does not know it can open them.
struct UndoJournal: Codable, Equatable, Sendable {
    var offer: UndoOffer?
    /// Counts the steps; the latest is the one placements join.
    var steps: UInt32 = 0
    var stepIsOpen = false

    /// No keys: `World` must be able to synthesize its coding, which the
    /// overloads below then keep the journal out of.
    private enum CodingKeys: CodingKey {}

    /// Ends the offer and closes its step.
    mutating func close() {
        offer = nil
        stepIsOpen = false
    }
}

/// With these two, `World`'s synthesized coding writes no key for the
/// journal at all.
extension KeyedEncodingContainer {
    mutating func encode(_: UndoJournal, forKey _: Key) throws {}
}

extension KeyedDecodingContainer {
    func decode(_: UndoJournal.Type, forKey _: Key) throws -> UndoJournal {
        UndoJournal()
    }
}

public extension World {
    var undoOffer: UndoOffer? {
        undoJournal.offer
    }

    /// This world as a save holds it: a queued undo done, and no command
    /// that a build without undo cannot read. An undo queued behind another
    /// command of the player's, which could overtake it, is dropped, so a
    /// save never pays back what the game in play would not.
    func settledForSave() -> World {
        var settled = self
        settled.pendingCommands = []
        var overtaken = false
        for command in pendingCommands {
            switch command {
            case .beginUndoStep:
                continue
            case let .undoPlacement(step):
                guard !overtaken, !economy.gameOver else { continue }
                var events: [WorldEvent] = []
                settled.applyUndo(step: step, events: &events)
                continue
            default:
                overtaken = overtaken || !command.isRivalTurn
            }
            settled.pendingCommands.append(command)
        }
        settled.undoJournal = UndoJournal()
        return settled
    }
}

extension World {
    mutating func openUndoStep() {
        undoJournal.steps &+= 1
        undoJournal.stepIsOpen = true
    }

    /// Notes a player placement and what each store gave for it.
    mutating func recordForUndo(_ id: EntityID, paid: Int64, materials: [EntityID: [Good: Int]]) {
        // Built outside a step: the offer has moved on.
        guard undoJournal.stepIsOpen, let building = buildings[id] else {
            undoJournal.close()
            return
        }
        let placement = UndoOffer.Placement(
            building: id, kind: building.kind, anchor: building.anchor, paid: paid,
            materials: materials, delivered: building.materialsDelivered
        )
        let step = undoJournal.steps
        guard undoJournal.offer?.step == step else {
            undoJournal.offer = UndoOffer(step: step, placements: [placement], placedAtTick: tickCount)
            return
        }
        // A step is one building, or one stretch of road.
        guard building.kind == .road, undoJournal.offer?.placements.last?.kind == .road else {
            undoJournal.close()
            return
        }
        undoJournal.offer?.placements.append(placement)
        undoJournal.offer?.placedAtTick = tickCount
    }

    /// Notes a row of decorations. A step holds one command's pieces, or buildings.
    mutating func recordForUndo(_ row: UndoOffer.Row) {
        let step = undoJournal.steps
        guard undoJournal.stepIsOpen, undoJournal.offer?.step != step else {
            undoJournal.close()
            return
        }
        undoJournal.offer = UndoOffer(step: step, placements: [], placedAtTick: tickCount, row: row)
    }

    /// Runs after the tick's systems: ends an offer that can no longer be
    /// taken up.
    mutating func expireUndoOffer(events: [WorldEvent]) {
        guard let offer = undoJournal.offer else { return }
        let ids = Set(offer.placements.map(\.building))
        let worked = events.contains { event in
            switch event {
            case let .productionCycleCompleted(producer, _): ids.contains(producer)
            case let .forestPlanted(_, forester): ids.contains(forester)
            default: false
            }
        }
        if worked || economy.gameOver || !undoStillHolds(offer) {
            undoJournal.close()
        }
    }

    mutating func applyUndo(step: UInt32, events: inout [WorldEvent]) {
        guard let offer = undoJournal.offer, offer.step == step else { return }
        undoJournal.close()
        guard undoStillHolds(offer) else { return }
        // A season that has closed keeps its figures.
        let sameSeason = offer.placedAtTick / CalendarState.ticksPerSeason == tickCount / CalendarState.ticksPerSeason
        for placement in offer.placements {
            takeBack(placement, inSameSeason: sameSeason, events: &events)
        }
        if let row = offer.row {
            takeBack(row)
        }
    }

    /// Whether everything the step built is still as placed: young enough,
    /// not burning, and no good has moved in or out of it.
    private func undoStillHolds(_ offer: UndoOffer) -> Bool {
        guard tickCount - offer.placedAtTick < UndoOffer.windowTicks,
              offer.placements.allSatisfy(isUntouched),
              offer.row?.pieces.allSatisfy({ decorations?.holds($0) == true }) ?? true
        else { return false }
        let ids = Set(offer.placements.map(\.building))
        let carried = carriers.values.contains { ids.contains($0.mission.source) || ids.contains($0.mission.destination) }
        let sailedTo = routes.values.contains { route in
            ids.contains { route.waypoints.contains(.port(id: $0)) }
        }
        return !carried && !sailedTo
    }

    private func isUntouched(_ placement: UndoOffer.Placement) -> Bool {
        guard let building = buildings[placement.building],
              building.owner == .player,
              building.state != .burning,
              building.materialsDelivered == placement.delivered,
              building.commissionTicksLeft == 0,
              building.projectStages == 0
        else { return false }
        let stored = stockpiles[placement.building]?.totalStored ?? 0
        let supplied = populations[placement.building]?.stock.values.contains { $0 > 0 } ?? false
        return stored == 0 && !supplied
    }

    private mutating func takeBack(
        _ placement: UndoOffer.Placement,
        inSameSeason: Bool,
        events: inout [WorldEvent]
    ) {
        let id = placement.building
        guard let building = buildings[id] else { return }
        if inSameSeason, building.state == .operational {
            forgetConstruction(of: building)
        }
        credit(placement.paid, to: .player)
        for (store, goods) in placement.materials {
            for (good, amount) in goods {
                stockpiles[store]?.putBack(good, amount: amount)
            }
        }
        remove(building)
        productions[id] = nil
        populations[id] = nil
        carrierCountByProducer[id] = nil
        events.append(.buildingDemolished(building: id, kind: building.kind, anchor: building.anchor))
    }
}
