import CityCore
import Foundation

/// The town names on the title screen.
extension TitleScreenViewModel {
    /// "Saltmere · 1206" for the town Continue opens, from what is known
    /// without reading its save.
    func cachedContinueTown() -> String? {
        guard let save = mostRecentSave, let details = saveStore.cachedDetails(gameID: save.gameID) else { return nil }
        return continueText(details, gameID: save.gameID)
    }

    /// Reads what the Continue line needs and nothing is known of: the town
    /// itself, and the towns it is numbered with. Off the main actor, one save
    /// at a time, so the title is up and usable meanwhile.
    public func loadContinueTown() async {
        guard let save = mostRecentSave else { return }
        let cached = saveStore.cachedDetails(gameID: save.gameID)
        let found = cached == nil ? await readTowns([save.gameID]) : [:]
        guard mostRecentSave == save else { return }
        guard let read = cached ?? found[save.gameID] else { return await nameContinueTown(save) }
        let details = latest(read, gameID: save.gameID)
        continueTown = continueText(details, gameID: save.gameID)
        guard details.isNumbered else { return }
        let unknown = ((try? saveStore.listSaves()) ?? []).map(\.gameID)
            .filter { $0 != save.gameID && saveStore.storedDetails(gameID: $0) == nil }
        let others = await readTowns(unknown)
        guard mostRecentSave == save, !others.isEmpty else { return }
        continueTown = continueText(latest(details, gameID: save.gameID), gameID: save.gameID, read: others)
    }

    /// For a town with no details, which still has a name.
    private func nameContinueTown(_ save: SaveSummary) async {
        let saveStore = saveStore
        let name = await Task.detached(priority: .userInitiated) {
            saveStore.defaultName(gameID: save.gameID)
        }.value
        guard mostRecentSave == save else { return }
        continueTown = name
    }

    /// Asked for after every read: the town may have been renamed during it.
    /// Stored details that don't match the save, as after a failed write, give
    /// only the name.
    private func latest(_ read: TownDetails, gameID: UUID) -> TownDetails {
        if let current = saveStore.cachedDetails(gameID: gameID) { return current }
        guard let stored = saveStore.storedDetails(gameID: gameID) else { return read }
        var latest = read
        latest.name = stored.name
        return latest
    }

    /// After a rename, which can change the name or the number under Continue.
    func refreshContinueTown() {
        guard let save = mostRecentSave, let details = saveStore.storedDetails(gameID: save.gameID) else { return }
        continueTown = continueText(details, gameID: save.gameID)
    }

    private func readTowns(_ gameIDs: [UUID]) async -> [UUID: TownDetails] {
        let saveStore = saveStore
        var found: [UUID: TownDetails] = [:]
        for gameID in gameIDs where !Task.isCancelled {
            found[gameID] = await Task.detached(priority: .userInitiated) {
                saveStore.readTown(gameID: gameID).details
            }.value
        }
        return found
    }

    /// A town was deleted or added. It may be the one Continue offers now, or
    /// the last one is gone.
    func townsChanged() {
        let offered = mostRecentSave
        refreshMostRecentSave()
        // With the same town still offered, nothing would read it again.
        if continueTown == nil, mostRecentSave == offered { refreshContinueTown() }
        if savedTowns?.towns.isEmpty == true { savedTowns = nil }
    }

    /// For the backup card, without reading the save again. Stored details name
    /// the town even when they describe the damaged save.
    func townName(gameID: UUID, loaded world: World) -> String? {
        guard let details = saveStore.storedDetails(gameID: gameID)
            ?? saveStore.loadedDetails(gameID: gameID, world: world)
        else { return nil }
        return title(of: details, gameID: gameID)
    }

    private func continueText(_ details: TownDetails, gameID: UUID, read: [UUID: TownDetails] = [:]) -> String? {
        title(of: details, gameID: gameID, read: read).map { "\($0) · \(ChapterText.year(details.year))" }
    }

    /// A scenario or chapter title needs the other towns, to number it. `read`
    /// holds those nothing is stored about.
    private func title(of details: TownDetails, gameID: UUID, read: [UUID: TownDetails] = [:]) -> String? {
        var towns = [gameID: details]
        if details.isNumbered {
            for save in (try? saveStore.listSaves()) ?? [] where save.gameID != gameID {
                towns[save.gameID] = saveStore.storedDetails(gameID: save.gameID) ?? read[save.gameID]
            }
        }
        return TownTitles.titles(towns, progress: campaignProgress)[gameID]
    }
}
