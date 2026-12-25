import CityCore
import CityPersistence
import CityUI
import Foundation

/// Bridges `SaveStore` into CityUI's `SaveStoreFacade`, so CityUI stays free of persistence.
struct TitleSaveStore: SaveStoreFacade {
    let store: SaveStore
    let hub: AutosaveHub

    func endLeftoverGame() {
        hub.endGame()
    }

    func mostRecentSave() throws -> SaveSummary? {
        try store.mostRecentSave().map(summary)
    }

    func listSaves() throws -> [SaveSummary] {
        try store.listSaves().map(summary)
    }

    private func summary(_ meta: SaveMetadata) -> SaveSummary {
        SaveSummary(gameID: meta.gameID, writeDate: meta.writeDate, displayName: meta.displayName)
    }

    func load(gameID: UUID) throws -> World {
        try store.load(gameID: gameID)
    }

    func newTownID() -> UUID {
        store.newTownID()
    }

    func noteScenario(_ scenario: Scenario, for gameID: UUID) {
        store.noteScenario(scenario.rawValue, for: gameID)
    }

    func renameTown(gameID: UUID, to name: String?) throws {
        try store.rename(gameID: gameID, to: name)
        hub.noteRenamed(gameID)
    }

    func deleteTown(gameID: UUID) throws {
        try store.delete(gameID: gameID)
        hub.noteDeleted(gameID)
    }

    func townHistory(gameID: UUID) -> TownHistory {
        TownHistory(
            now: store.currentState(gameID: gameID).map(Self.save),
            earlier: store.earlierSaves(gameID: gameID).map(Self.save)
        )
    }

    func openEarlierSave(_ save: TownSave, of gameID: UUID, named name: String) throws -> UUID {
        try store.openAsNewTown(from: save.file, of: gameID, named: name)
    }

    private static func save(_ state: EarlierSave) -> TownSave {
        let kind: TownSave.Kind = switch state.kind {
        case .current: .now
        case .previous: .previous
        case .checkpoint: .checkpoint
        case .sessionStart: .sessionStart
        }
        return TownSave(
            kind: kind, writtenAt: state.writtenAt ?? .distantPast,
            date: GameDate(year: state.summary.year, season: state.season),
            residents: state.summary.residents, file: state.file
        )
    }

    func cachedDetails(gameID: UUID) -> TownDetails? {
        store.currentInfo(gameID: gameID).map(Self.details)
    }

    func storedDetails(gameID: UUID) -> TownDetails? {
        store.storedInfo(gameID: gameID).map(Self.details)
    }

    func loadedDetails(gameID: UUID, world: World) -> TownDetails? {
        store.townInfo(gameID: gameID, loaded: world).map(Self.details)
    }

    func readTown(gameID: UUID) -> TownReading {
        do {
            return try .ready(Self.details(store.townInfo(gameID: gameID)))
        } catch SaveError.unknownVersion {
            return .needsUpdate(storedDetails(gameID: gameID))
        } catch {
            return .unreadable(storedDetails(gameID: gameID))
        }
    }

    func defaultName(gameID: UUID) -> String? {
        store.defaultName(for: gameID)
    }

    private static func details(_ info: TownInfo) -> TownDetails {
        let origin: TownDetails.Origin = switch info.origin {
        case .freePlay: .freePlay
        case let .scenario(id): Scenario(rawValue: id).map(TownDetails.Origin.scenario) ?? .freePlay
        case let .chapter(id): .chapter(id)
        }
        let outcome: TownDetails.Outcome = switch info.summary.outcome {
        case .running: .running
        case .won: .won
        case .lost: .lost
        }
        return TownDetails(
            name: info.name, defaultName: info.defaultName, origin: origin, created: info.created,
            age: info.summary.age, year: info.summary.year, residents: info.summary.residents,
            outcome: outcome, goalsMet: info.summary.goalsMet, goalsTotal: info.summary.goalsTotal
        )
    }

    func loadReportingBackup(gameID: UUID) throws -> LoadedTown {
        let loaded = try store.loadReportingSource(gameID: gameID)
        store.keepSessionStart(gameID: gameID, loaded: loaded)
        let backup: LoadedBackup? = switch loaded.source {
        case .save: nil
        case let .backup(writtenAt): LoadedBackup(writtenAt: writtenAt)
        }
        return LoadedTown(world: loaded.world, backup: backup)
    }
}
