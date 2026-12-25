import Foundation

extension SaveStore {
    /// Nil until the town's details are stored.
    func label(gameID: UUID) -> TownLabel? {
        storedInfo(gameID: gameID).map {
            TownLabel(name: $0.name, renamedAt: $0.renamedAt, defaultName: $0.defaultName, origin: $0.origin)
        }
    }

    /// Takes the record's label into the town's details, reading the save for
    /// them when none are stored, and returns what they say then. Writes the
    /// details alone, never the save. Nil when there are none to be had.
    func takeLabel(_ record: TownLabel?, gameID: UUID) -> TownLabel? {
        if storedInfo(gameID: gameID) == nil { _ = try? townInfo(gameID: gameID) }
        return fileLock.withLock {
            guard let ours = label(gameID: gameID) else { return nil }
            guard let record else { return ours }
            let merged = ours.merged(with: record)
            if merged != ours { try? writeLabel(merged, gameID: gameID) }
            return merged
        }
    }

    private func writeLabel(_ label: TownLabel, gameID: UUID) throws {
        let data = try JSONEncoder().encode(label)
        let new = try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
        try editInfo(gameID: gameID) { fields in
            // A missing name isn't encoded, so it can't replace one.
            fields["name"] = nil
            fields["renamedAt"] = nil
            fields.merge(new) { _, new in new }
        }
    }
}
