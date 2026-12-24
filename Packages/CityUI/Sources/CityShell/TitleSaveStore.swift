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

    func loadReportingBackup(gameID: UUID) throws -> LoadedTown {
        let loaded = try store.loadReportingSource(gameID: gameID)
        let backup: LoadedBackup? = switch loaded.source {
        case .save: nil
        case let .backup(writtenAt): LoadedBackup(writtenAt: writtenAt)
        }
        return LoadedTown(world: loaded.world, backup: backup)
    }
}
