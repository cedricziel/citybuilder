import Foundation

/// The game saves often and on its own, so an autosave uploads at most once
/// every five minutes per town (design D12 of `safe-town-saves`). Any other
/// save uploads as soon as it is written.
extension TVSaveSync {
    static let autosaveUploadInterval: TimeInterval = 300

    /// Call after a save that can't wait: a manual save, a rename, and leaving
    /// the game or the foreground, also when that wrote nothing new.
    public func didSave(gameID: UUID) async {
        urgent.insert(gameID)
        addPendingUploads([gameID])
        await serialized { await $0.uploadPass() }
    }

    /// Call after an autosave during play. Held back, it stays pending, and
    /// goes up with a later save or at the next launch.
    public func didAutosave(gameID: UUID) async {
        addPendingUploads([gameID])
        await serialized { await $0.uploadPass() }
    }

    /// False for a town with no upload in the last interval. A clock set back
    /// makes the upload look like the future, which counts as long ago.
    func waitsForInterval(_ gameID: UUID) -> Bool {
        guard !urgent.contains(gameID), let last = uploadedAt[gameID] else { return false }
        let elapsed = clock.now().timeIntervalSince(last)
        return elapsed >= 0 && elapsed < Self.autosaveUploadInterval
    }
}
