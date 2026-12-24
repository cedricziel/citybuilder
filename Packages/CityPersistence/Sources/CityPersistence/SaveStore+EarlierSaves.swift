import CityCore
import Foundation

/// An earlier state of a town that can be opened.
public struct EarlierSave: Sendable, Equatable {
    public enum Kind: Sendable, Equatable {
        /// The town as it is now, to compare with.
        case current
        /// The save before the current one.
        case previous
        case checkpoint
        /// What the last session started from.
        case sessionStart
    }

    public let kind: Kind
    public let writtenAt: Date?
    public let season: Season
    public let summary: TownInfo.Summary
    /// Where it is kept, for `openAsNewTown`.
    public let file: URL
}

extension SaveStore {
    /// Design D8: three checkpoints, at least ten minutes apart.
    static let checkpointSpacing: TimeInterval = 600
    static let checkpointLimit = 3

    /// The town is being opened from `loaded`: that state is kept until the
    /// town is opened again. A lost town keeps the start from before.
    public func keepSessionStart(gameID: UUID, loaded: LoadedSave) {
        guard !loaded.world.isLost else { return }
        let source = loaded.source == .save ? url(for: gameID) : backupURL(for: gameID)
        fileLock.withLock { startsToKeep[gameID] = source }
        upkeep.async { [self] in
            fileLock.withLock { copySessionStart(gameID: gameID) }
        }
    }

    /// The earlier states of a town that can be opened, newest first. Decodes
    /// each one: call it off the main actor.
    public func earlierSaves(gameID: UUID) -> [EarlierSave] {
        let files = fileLock.withLock {
            let kept = [Kept(kind: .previous, url: backupURL(for: gameID))]
                + checkpoints(of: gameID).map { Kept(kind: .checkpoint, url: $0.url) }
                + [Kept(kind: .sessionStart, url: sessionStartURL(for: gameID))]
            return kept.compactMap { file in (try? writer.read(from: file.url)).map { (file, $0) } }
        }
        // Outside the lock, so that no save waits for it.
        return files.compactMap { file, data in state(file.kind, data, file: file.url) }
            .sorted { ($0.writtenAt ?? .distantPast) > ($1.writtenAt ?? .distantPast) }
    }

    /// The town's own save, nil when it doesn't open. Decodes it: call it off
    /// the main actor.
    public func currentState(gameID: UUID) -> EarlierSave? {
        let url = url(for: gameID)
        guard let data = try? fileLock.withLock({ try writer.read(from: url) }) else { return nil }
        return state(.current, data, file: url)
    }

    private func state(_ kind: EarlierSave.Kind, _ data: Data, file: URL) -> EarlierSave? {
        guard let world = try? decode(data) else { return nil }
        return EarlierSave(
            kind: kind, writtenAt: try? JSONDecoder().decode(WrittenAt.self, from: data).writtenAt,
            season: world.date.season, summary: TownInfo.Summary(world: world), file: file
        )
    }

    /// Makes a new town from the earlier save in `file`, leaving the town it
    /// came from alone. A copy gives up no earlier save: on a full disk it
    /// fails, and nothing of it stays.
    public func openAsNewTown(from file: URL, of gameID: UUID, named name: String) throws -> UUID {
        do {
            let data = try fileLock.withLock { try writer.read(from: file) }
            let world = try decode(data)
            let copy = newTownID()
            // The save doesn't hold a scenario; a chapter it does.
            if case let .scenario(scenario)? = storedInfo(gameID: gameID)?.origin { noteScenario(scenario, for: copy) }
            try fileLock.withLock {
                // Written, not cloned: its new date makes it the newest town.
                try writer.write(data, to: url(for: copy))
                noteSaved(world, gameID: copy)
            }
            do {
                // Fails when the details didn't fit: without its name the copy
                // would pass for the town it came from.
                try rename(gameID: copy, to: name)
            } catch {
                try? delete(gameID: copy)
                throw error
            }
            return copy
        } catch let error as SaveError {
            throw error
        } catch {
            throw SaveError.ioFailed(reason: "\(error)")
        }
    }

    /// Waits for checkpoints still being written. For tests.
    func finishUpkeep() {
        upkeep.sync {}
    }

    // MARK: - Files

    func earlierFolder(for gameID: UUID) -> URL {
        baseDirectory.appendingPathComponent("earlier", isDirectory: true)
            .appendingPathComponent(gameID.uuidString, isDirectory: true)
    }

    private func sessionStartURL(for gameID: UUID) -> URL {
        earlierFolder(for: gameID).appendingPathComponent("start.json")
    }

    /// Everything in a town's folder, half-made copies included.
    func earlierFiles(of gameID: UUID) -> [URL] {
        let folder = earlierFolder(for: gameID)
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return names.map { folder.appendingPathComponent($0) }
    }

    /// Named `<number>-<seconds>.json`: the number gives the order, even after
    /// the clock was set back.
    private struct Checkpoint {
        let number: Int
        let seconds: Int
        let url: URL

        init?(_ url: URL) {
            let parts = url.deletingPathExtension().lastPathComponent.split(separator: "-").compactMap { Int($0) }
            guard url.pathExtension == "json", parts.count == 2 else { return nil }
            (number, seconds, self.url) = (parts[0], parts[1], url)
        }
    }

    /// Oldest first.
    private func checkpoints(of gameID: UUID) -> [Checkpoint] {
        earlierFiles(of: gameID).compactMap(Checkpoint.init).sorted { $0.number < $1.number }
    }

    // MARK: - Upkeep

    /// Called under `fileLock`.
    func copySessionStart(gameID: UUID) {
        guard let source = startsToKeep.removeValue(forKey: gameID) else { return }
        try? writer.copy(source, to: sessionStartURL(for: gameID))
    }

    /// Copies the save just written, off the caller's thread: nothing is
    /// encoded again, and a copy that fails is only a missing checkpoint.
    /// Also finishes a prune that was interrupted. Called under `fileLock`.
    func keepCheckpoint(gameID: UUID, writtenAt date: Date) {
        let written = stamp(gameID: gameID)
        upkeep.async { [self] in
            fileLock.withLock {
                // Replaced or deleted since: that write sees to itself.
                guard stamp(gameID: gameID) == written else { return }
                let seconds = Int(date.timeIntervalSince1970)
                var kept = checkpoints(of: gameID)
                // A clock set back makes the newest look like the future, which counts as due.
                let age = kept.last.map { TimeInterval(seconds - $0.seconds) }
                if age.map({ $0 >= Self.checkpointSpacing || $0 < 0 }) ?? true {
                    let name = "\((kept.last?.number ?? 0) + 1)-\(seconds).json"
                    try? writer.copy(url(for: gameID), to: earlierFolder(for: gameID).appendingPathComponent(name))
                    kept = checkpoints(of: gameID)
                }
                let halfMade = earlierFiles(of: gameID).filter { $0.pathExtension == "tmp" }
                for file in kept.dropLast(Self.checkpointLimit).map(\.url) + halfMade {
                    try? writer.remove(at: file)
                }
            }
        }
    }

    // MARK: - A full disk

    /// The current save wins over earlier ones: on a full disk they are given
    /// up, oldest first, until it fits. Called under `fileLock`.
    func writeMakingRoom(_ data: Data, to url: URL) throws {
        var expendable: [URL]?
        while true {
            do {
                return try writer.write(data, to: url)
            } catch {
                guard Self.isOutOfSpace(error) else { throw error }
                var files = expendable ?? expendableEarlierSaves()
                guard removeOne(of: &files) else { throw error }
                expendable = files
            }
        }
    }

    private static func isOutOfSpace(_ error: Error) -> Bool {
        let error = error as NSError
        if error.domain == NSCocoaErrorDomain, error.code == NSFileWriteOutOfSpaceError { return true }
        if error.domain == NSPOSIXErrorDomain, error.code == Int(ENOSPC) { return true }
        return (error.userInfo[NSUnderlyingErrorKey] as? Error).map(isOutOfSpace) ?? false
    }

    /// Any town's, checkpoints before session starts, oldest first. Never the
    /// last copy of a town that still opens.
    private func expendableEarlierSaves() -> [URL] {
        let root = baseDirectory.appendingPathComponent("earlier", isDirectory: true)
        let towns = ((try? FileManager.default.contentsOfDirectory(atPath: root.path)) ?? []).compactMap(UUID.init)
        let files = towns.flatMap { town in
            let last = lastReadableCopy(of: town)
            return earlierFiles(of: town).filter { $0 != last }
        }
        let checkpoints = files.compactMap(Checkpoint.init).sorted { $0.seconds < $1.seconds }.map(\.url)
        return checkpoints + files.filter { $0.lastPathComponent == "start.json" }
    }

    /// When neither the save nor the backup opens, the newest earlier save that does.
    private func lastReadableCopy(of gameID: UUID) -> URL? {
        guard openedAt(url(for: gameID)) == nil, openedAt(backupURL(for: gameID)) == nil else { return nil }
        return earlierFiles(of: gameID)
            .compactMap { file in openedAt(file).map { (file: file, writtenAt: $0) } }
            .max { $0.writtenAt < $1.writtenAt }?.file
    }

    /// When the save in `file` was written; nil when it doesn't open.
    private func openedAt(_ file: URL) -> Date? {
        guard let data = try? writer.read(from: file), (try? decode(data)) != nil else { return nil }
        return (try? JSONDecoder().decode(WrittenAt.self, from: data).writtenAt) ?? .distantPast
    }

    private func removeOne(of files: inout [URL]) -> Bool {
        while !files.isEmpty {
            if (try? writer.remove(at: files.removeFirst())) != nil { return true }
        }
        return false
    }

    private struct WrittenAt: Decodable { let writtenAt: Date }

    private struct Kept {
        let kind: EarlierSave.Kind
        let url: URL
    }
}
