import Foundation

/// What `TVSaveSync` keeps in `UserDefaults`, which tvOS doesn't purge: the
/// pending uploads and deletions, the towns kept twice and each game's state at
/// its last sync.
extension TVSaveSync {
    static let pendingUploadsKey = "tvSaveSync.pendingUploads"
    static let pendingDeletionsKey = "tvSaveSync.pendingDeletions"
    static let syncedDatesKey = "tvSaveSync.syncedDates"
    static let syncedChangeTagsKey = "tvSaveSync.syncedChangeTags"
    static let syncedDigestsKey = "tvSaveSync.syncedDigests"
    /// Towns kept twice that the player hasn't seen, copy to original.
    static let unseenKeptTownsKey = "tvSaveSync.unseenKeptTowns"

    public var pendingUploads: Set<UUID> {
        Set((defaults.stringArray(forKey: Self.pendingUploadsKey) ?? []).compactMap(UUID.init(uuidString:)))
    }

    /// The player saw that these towns were kept twice.
    public func keptTownsSeen(_ towns: [KeptTown]) {
        var unseen = unseenKeptTowns
        for town in towns {
            unseen[town.copy.uuidString] = nil
        }
        defaults.set(unseen, forKey: Self.unseenKeptTownsKey)
    }

    var unseenKeptTowns: [String: String] {
        defaults.dictionary(forKey: Self.unseenKeptTownsKey) as? [String: String] ?? [:]
    }

    func noteKeptTwice(_ town: KeptTown) {
        var unseen = unseenKeptTowns
        unseen[town.copy.uuidString] = town.original.uuidString
        defaults.set(unseen, forKey: Self.unseenKeptTownsKey)
    }

    /// The unseen ones whose two towns are both still here.
    func keptTownsToShow() -> [KeptTown] {
        unseenKeptTowns.compactMap { copy, original in
            guard let copy = UUID(uuidString: copy), let original = UUID(uuidString: original),
                  store.exists(gameID: copy), store.exists(gameID: original)
            else { return nil }
            return KeptTown(original: original, copy: copy)
        }
        .sorted { $0.original.uuidString < $1.original.uuidString }
    }

    /// The record date of each game's last upload or download on this device.
    var syncedDates: [String: Date] {
        defaults.dictionary(forKey: Self.syncedDatesKey) as? [String: Date] ?? [:]
    }

    /// The record change tag of each game's last upload or download.
    var syncedChangeTags: [String: String] {
        defaults.dictionary(forKey: Self.syncedChangeTagsKey) as? [String: String] ?? [:]
    }

    /// The digest of each game's save at its last upload or download.
    var syncedDigests: [String: String] {
        defaults.dictionary(forKey: Self.syncedDigestsKey) as? [String: String] ?? [:]
    }

    func setSynced(_ date: Date, changeTag: String?, digest: String?, for gameID: UUID) {
        var dates = syncedDates
        dates[gameID.uuidString] = date
        defaults.set(dates, forKey: Self.syncedDatesKey)
        var tags = syncedChangeTags
        tags[gameID.uuidString] = changeTag
        defaults.set(tags, forKey: Self.syncedChangeTagsKey)
        // Last: stopped before this, the next pass compares again. The other
        // way round it would download over a backup.
        var digests = syncedDigests
        digests[gameID.uuidString] = digest
        defaults.set(digests, forKey: Self.syncedDigestsKey)
    }

    func addPendingUploads(_ ids: [UUID]) {
        guard !ids.isEmpty else { return }
        setPendingUploads(pendingUploads.union(ids))
    }

    func setPendingUploads(_ ids: Set<UUID>) {
        defaults.set(ids.map(\.uuidString).sorted(), forKey: Self.pendingUploadsKey)
    }

    /// Towns deleted here whose records aren't marked yet.
    var pendingDeletions: Set<UUID> {
        Set((defaults.stringArray(forKey: Self.pendingDeletionsKey) ?? []).compactMap(UUID.init(uuidString:)))
    }

    func setPendingDeletions(_ ids: Set<UUID>) {
        defaults.set(ids.map(\.uuidString).sorted(), forKey: Self.pendingDeletionsKey)
    }
}
