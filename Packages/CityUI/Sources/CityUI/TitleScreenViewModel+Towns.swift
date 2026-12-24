import Foundation

/// The town names on the title screen.
extension TitleScreenViewModel {
    /// "Saltmere · 1206" for the town Continue opens, from what is known
    /// without reading its save.
    func cachedContinueTown() -> String? {
        guard let save = mostRecentSave, let details = saveStore.cachedDetails(gameID: save.gameID) else { return nil }
        return continueText(details, gameID: save.gameID)
    }

    /// Reads the town Continue opens when nothing was known of it, off the
    /// main actor, so the title is up and usable meanwhile.
    public func loadContinueTown() async {
        guard continueTown == nil, let save = mostRecentSave else { return }
        let saveStore = saveStore
        let reading = await Task.detached(priority: .userInitiated) {
            saveStore.readTown(gameID: save.gameID)
        }.value
        guard mostRecentSave == save, let details = reading.details else { return }
        continueTown = continueText(details, gameID: save.gameID)
    }

    /// After a rename, which can change the name or the number under Continue.
    func refreshContinueTown() {
        guard let save = mostRecentSave, let details = saveStore.storedDetails(gameID: save.gameID) else { return }
        continueTown = continueText(details, gameID: save.gameID)
    }

    /// For the backup card. Stored details name the town even when its save is damaged.
    func townName(gameID: UUID) -> String? {
        guard let details = saveStore.storedDetails(gameID: gameID) ?? saveStore.readTown(gameID: gameID).details
        else { return nil }
        return title(of: details, gameID: gameID)
    }

    private func continueText(_ details: TownDetails, gameID: UUID) -> String? {
        title(of: details, gameID: gameID).map { "\($0) · \(ChapterText.year(details.year))" }
    }

    /// A scenario or chapter title needs the other towns, to number it.
    private func title(of details: TownDetails, gameID: UUID) -> String? {
        var towns = [gameID: details]
        if details.name == nil, details.origin != .freePlay {
            for save in (try? saveStore.listSaves()) ?? [] where save.gameID != gameID {
                towns[save.gameID] = saveStore.storedDetails(gameID: save.gameID)
            }
        }
        return TownTitles.titles(towns, progress: campaignProgress)[gameID]
    }
}
