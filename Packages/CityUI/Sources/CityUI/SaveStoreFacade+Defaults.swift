import CityCore
import Foundation

public extension SaveStoreFacade {
    /// For a shell that holds no game past its views.
    @MainActor func endLeftoverGame() {}

    /// For a store that names no towns.
    func newTownID() -> UUID {
        UUID()
    }

    /// For a store that names no towns.
    func renameTown(gameID _: UUID, to _: String?) throws {}

    func loadedDetails(gameID _: UUID, world: World) -> TownDetails? {
        TownDetails(world: world)
    }

    /// For a store that deletes nothing.
    func deleteTown(gameID _: UUID) throws {
        throw CocoaError(.featureUnsupported)
    }

    /// For a store that keeps no earlier saves.
    func townHistory(gameID _: UUID) -> TownHistory {
        TownHistory()
    }

    func openEarlierSave(_: TownSave, of _: UUID, named _: String) throws -> UUID {
        throw CocoaError(.featureUnsupported)
    }

    /// For a store that records no origins.
    func noteScenario(_: Scenario, for _: UUID) {}

    /// For a store that keeps no details.
    func cachedDetails(gameID _: UUID) -> TownDetails? {
        nil
    }

    func storedDetails(gameID _: UUID) -> TownDetails? {
        nil
    }

    func readTown(gameID: UUID) -> TownReading {
        (try? load(gameID: gameID)).map { .ready(TownDetails(world: $0)) } ?? .unreadable(nil)
    }

    /// For a store that names no towns.
    func defaultName(gameID _: UUID) -> String? {
        nil
    }

    /// For a store that keeps no backups.
    func loadReportingBackup(gameID: UUID) throws -> LoadedTown {
        try LoadedTown(world: load(gameID: gameID))
    }

    /// For a store that holds one save.
    func listSaves() throws -> [SaveSummary] {
        try mostRecentSave().map { [$0] } ?? []
    }
}
