import Foundation

/// A town sync kept twice: iCloud's copy is under `original`, this Apple TV's
/// under `copy`.
public struct TownKeptTwice: Equatable, Sendable {
    public let original: UUID
    public let copy: UUID

    public init(original: UUID, copy: UUID) {
        self.original = original
        self.copy = copy
    }
}

/// The banner over the title that says towns were kept twice. Spec:
/// `icloud-sync` / A conflict keeps both towns.
extension TitleScreenViewModel {
    /// OK within this time of the banner showing is a press that was already
    /// under way, for Continue.
    static let keptNoticeHold: TimeInterval = 0.8

    /// Raises the banner for `towns`, naming them now: the view reads it on
    /// every render.
    func noteKeptTwice(_ towns: [TownKeptTwice]) async {
        guard !towns.isEmpty else { return }
        keptTwice += towns
        keptNotice = await keptBanner()
    }

    private func keptBanner() async -> SessionBanner? {
        guard let first = keptTwice.first else { return nil }
        guard keptTwice.count == 1 else {
            return SessionBanner(
                title: GameText.string("title.keptTwice.manyTitle", keptTwice.count),
                description: GameText.string("title.keptTwice.manyMessage")
            )
        }
        let names = await keptNames([first.original, first.copy])
        return SessionBanner(
            title: GameText.string("title.keptTwice.title"),
            description: GameText.string("title.keptTwice.message", names[0], names[1])
        )
    }

    /// The towns' titles as Your Towns gives them, or a save's date for one
    /// that doesn't open and has nothing stored.
    private func keptNames(_ gameIDs: [UUID]) async -> [String] {
        let saves = (try? saveStore.listSaves()) ?? []
        var details: [UUID: TownDetails] = [:]
        for save in saves {
            details[save.gameID] = saveStore.storedDetails(gameID: save.gameID)
        }
        let unknown = gameIDs.filter { details[$0] == nil }
        await details.merge(readTowns(unknown)) { stored, _ in stored }
        let titles = TownTitles.titles(details, progress: campaignProgress)
        return gameIDs.map { id in titles[id] ?? saves.first { $0.gameID == id }?.displayName ?? "" }
    }

    private func reportSeen(_ towns: [TownKeptTwice]) {
        guard let cloudSync else { return }
        keptNoticeTask = Task { await cloudSync.keptTownsSeen(towns) }
    }

    func keptNoticeAppeared(at date: Date = Date()) {
        keptNoticeShown = date
    }

    func dismissKeptNotice(at date: Date = Date()) {
        guard let shown = keptNoticeShown, date.timeIntervalSince(shown) >= Self.keptNoticeHold else { return }
        reportSeen(keptTwice)
        keptTwice = []
        keptNotice = nil
        keptNoticeShown = nil
    }
}
