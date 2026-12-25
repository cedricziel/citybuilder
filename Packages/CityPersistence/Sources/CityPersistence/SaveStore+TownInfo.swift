import CityCore
import Foundation

public extension SaveStore {
    func infoURL(for gameID: UUID) -> URL {
        baseDirectory.appendingPathComponent("info", isDirectory: true).appendingPathComponent("\(gameID.uuidString).json")
    }

    /// The stored details, whether or not they still match the save. Reads one
    /// small file, never the save.
    func storedInfo(gameID: UUID) -> TownInfo? {
        guard let data = try? writer.read(from: infoURL(for: gameID)) else { return nil }
        return try? JSONDecoder().decode(TownInfo.self, from: data)
    }

    /// The stored details when they describe the save on disk.
    func currentInfo(gameID: UUID) -> TownInfo? {
        guard let info = storedInfo(gameID: gameID), info.save == stamp(gameID: gameID),
              info.saveVersion ?? SaveFile.currentVersion <= SaveFile.currentVersion
        else { return nil }
        return info
    }

    /// Details that describe the save, read from the save when the stored ones
    /// don't. That decodes a whole town: call it off the main actor. Throws
    /// when the save can't be read, and leaves the stored details alone.
    func townInfo(gameID: UUID) throws -> TownInfo {
        if let info = currentInfo(gameID: gameID) { return info }
        guard let stamp = stamp(gameID: gameID) else { throw SaveError.ioFailed(reason: "no save") }
        // Decoded outside the lock, so that no save waits for it.
        return try rebuild(from: worldForInfo(gameID: gameID), gameID: gameID, save: stamp)
    }

    /// `townInfo` for a caller that has just loaded the town, so its save
    /// isn't read again. Nil when there is no save.
    func townInfo(gameID: UUID, loaded world: World) -> TownInfo? {
        currentInfo(gameID: gameID) ?? stamp(gameID: gameID).map { rebuild(from: world, gameID: gameID, save: $0) }
    }

    /// An ID for a new town. Its default name is one no other town has, and
    /// follows from the ID alone, so it comes out the same if it is ever lost.
    func newTownID() -> UUID {
        let taken = takenNames()
        for _ in 0 ..< 1000 {
            let gameID = UUID()
            if !taken.contains(TownNames.preferred(for: gameID)) { return gameID }
        }
        return UUID()
    }

    /// The player's own name for a town, nil to go back to its original one.
    /// Writes the details alone, never the save, so a town that can't be
    /// opened keeps its save as it is. Throws when there are no details to
    /// write into.
    func rename(gameID: UUID, to name: String?, at date: Date = Date()) throws {
        try fileLock.withLock {
            try editInfo(gameID: gameID) { fields in
                // Confirming the name a town has isn't a rename, or it would
                // win over one given elsewhere.
                guard fields["name"] as? String != name else { return }
                fields["name"] = name
                // Whole seconds come back from CloudKit as they went.
                fields["renamedAt"] = date.timeIntervalSinceReferenceDate.rounded(.down)
            }
        }
    }

    /// Where a new town comes from, for its first save. Only a scenario needs
    /// saying: the save holds its chapter.
    func noteScenario(_ scenarioID: String, for gameID: UUID) {
        scenarios.withLock { $0[gameID] = scenarioID }
    }
}

extension SaveStore {
    /// Call with the file lock held. Edited as plain JSON, so that fields a
    /// newer version wrote survive.
    func editInfo(gameID: UUID, _ edit: (inout [String: Any]) -> Void) throws {
        let url = infoURL(for: gameID)
        let data = try writer.read(from: url)
        _ = try JSONDecoder().decode(TownInfo.self, from: data)
        guard var fields = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { throw SaveError.ioFailed(reason: "details are not an object") }
        edit(&fields)
        try writer.write(JSONSerialization.data(withJSONObject: fields), to: url)
    }

    /// Stores the details of `world`, unless the save changed meanwhile.
    private func rebuild(from world: World, gameID: UUID, save: TownInfo.Stamp) -> TownInfo {
        fileLock.withLock {
            let info = info(of: world, gameID: gameID, save: save)
            if stamp(gameID: gameID) == save { write(info, gameID: gameID) }
            return info
        }
    }

    /// Called with the file lock held, after `world` was written.
    func noteSaved(_ world: World, gameID: UUID) {
        guard let stamp = stamp(gameID: gameID) else { return }
        write(info(of: world, gameID: gameID, save: stamp), gameID: gameID)
    }

    /// Never fails a save: lost details are rebuilt.
    private func write(_ info: TownInfo, gameID: UUID) {
        guard let data = try? JSONEncoder().encode(info) else { return }
        try? writer.write(data, to: infoURL(for: gameID))
    }

    func info(of world: World, gameID: UUID, save: TownInfo.Stamp) -> TownInfo {
        let stored = storedInfo(gameID: gameID)
        let scenario = scenarios.withLock { $0[gameID] }
        let origin = world.chapterRules.chapterID.map(TownInfo.Origin.chapter)
            ?? stored?.origin
            ?? scenario.map(TownInfo.Origin.scenario)
            ?? .freePlay
        return TownInfo(
            name: stored?.name,
            renamedAt: stored?.renamedAt,
            defaultName: stored?.defaultName ?? defaultName(for: gameID),
            origin: origin,
            created: stored?.created ?? save.modified,
            summary: TownInfo.Summary(world: world),
            save: save,
            saveVersion: SaveFile.currentVersion
        )
    }

    /// The default name of a town that has none stored. Towns in the same
    /// state are named together, so the order they are read in doesn't matter.
    /// A player's own names don't count: renaming one town never moves another.
    private func defaultName(for gameID: UUID) -> String {
        var taken: Set<String> = []
        var unnamed = [gameID]
        for other in savedTownIDs() where other != gameID {
            if let info = storedInfo(gameID: other) {
                taken.insert(info.defaultName)
            } else {
                unnamed.append(other)
            }
        }
        return TownNames.assign(to: unnamed, avoiding: taken)[gameID] ?? TownNames.preferred(for: gameID)
    }

    /// Reads without the lock, which is safe because a write replaces a file
    /// whole. A damaged save is described by its backup.
    private func worldForInfo(gameID: UUID) throws -> World {
        do {
            return try decode(writer.read(from: url(for: gameID)))
        } catch let error as SaveError {
            if case .unknownVersion = error { throw error }
            guard let data = try? writer.read(from: backupURL(for: gameID)), let world = try? decode(data) else { throw error }
            return world
        }
    }

    /// The names towns hold: stored, or due to a town with nothing stored.
    func takenNames() -> Set<String> {
        var taken: Set<String> = []
        for gameID in savedTownIDs() {
            if let info = storedInfo(gameID: gameID) {
                taken.formUnion([info.defaultName, info.name].compactMap(\.self))
            } else {
                taken.insert(TownNames.preferred(for: gameID))
            }
        }
        return taken
    }

    private func savedTownIDs() -> [UUID] {
        ((try? listSaves()) ?? []).map(\.gameID)
    }

    func stamp(gameID: UUID) -> TownInfo.Stamp? {
        // Not `resourceValues`: a URL keeps what it read the first time.
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: url(for: gameID).path),
              let size = attributes[.size] as? Int,
              let modified = attributes[.modificationDate] as? Date
        else { return nil }
        return TownInfo.Stamp(size: size, modified: modified)
    }
}
