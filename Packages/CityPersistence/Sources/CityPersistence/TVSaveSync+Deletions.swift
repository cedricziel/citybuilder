import Foundation

/// A town deleted on one Apple TV leaves a marker on its record, so that
/// another with a copy doesn't upload it again. Play the deleting one hadn't
/// seen wins (design D11 of `safe-town-saves`).
extension TVSaveSync {
    /// Call after a town was deleted here. It is remembered until iCloud has
    /// the marker.
    public func didDelete(gameID: UUID) async {
        setPendingDeletions(pendingDeletions.union([gameID]))
        setPendingUploads(pendingUploads.subtracting([gameID]))
        await serialized { await $0.uploadPass() }
    }

    /// Carries out a deletion made here. True while the town stays deleted, so
    /// that it isn't downloaded.
    func settleDeletion(gameID: UUID, remote: CloudRecordSummary?) async -> Bool {
        guard pendingDeletions.contains(gameID) else { return false }
        // Still here, so the deletion didn't happen.
        if store.exists(gameID: gameID) {
            forgetDeletion(gameID)
            return false
        }
        guard let remote, remote.deletedAt == nil else {
            handOver(gameID)
            return true
        }
        if !isLastSynced(remote) {
            guard let record = try? await call({ try await $0.fetchLatest(gameID: gameID) }) else { return true }
            // Played elsewhere since, so the town comes back.
            guard SaveStore.digest(record.body) == syncedDigests[gameID.uuidString] else {
                handOver(gameID)
                return false
            }
        }
        let deviceID = deviceID
        let expecting = Self.expectation(replacing: remote)
        do {
            try await call { try await $0.markDeleted(gameID: gameID, deviceID: deviceID, expecting: expecting) }
            handOver(gameID)
        } catch {
            // Tried again at the next pass.
        }
        return true
    }

    /// The record says what becomes of the town from here on, so a later
    /// download of it is wanted: the store lets it be written again.
    private func handOver(_ gameID: UUID) {
        forgetDeletion(gameID)
        store.revive(gameID: gameID)
    }

    private func forgetDeletion(_ gameID: UUID) {
        setPendingDeletions(pendingDeletions.subtracting([gameID]))
    }
}
