import CityCore
import CryptoKit
import Foundation
import os

/// Which platform's save location applies. Apple TV has no persistent
/// local storage, so its saves live in Caches with iCloud as the durable
/// copy.
public enum SavePlatform: Sendable {
    case standard
    case appleTV

    public static var current: SavePlatform {
        #if os(tvOS)
        .appleTV
        #else
        .standard
        #endif
    }

    var searchPathDirectory: FileManager.SearchPathDirectory {
        switch self {
        case .standard: .applicationSupportDirectory
        case .appleTV: .cachesDirectory
        }
    }
}

/// The age of a snapshot: the store never replaces a save with one taken before it.
public struct SaveTicket: Sendable, Comparable {
    fileprivate let number: UInt64

    public static func < (lhs: SaveTicket, rhs: SaveTicket) -> Bool {
        lhs.number < rhs.number
    }
}

/// A town and the file it was read from.
public struct LoadedSave: Sendable {
    public enum Source: Sendable, Equatable {
        case save
        /// The save was damaged; this is the one before it, written at `writtenAt`.
        case backup(writtenAt: Date?)
    }

    public let world: World
    public let source: Source
}

/// Save/load store. Resolves paths under the platform's save directory,
/// writes atomically, validates integrity on load, and applies forward
/// migrations. Reads and writes of the save files run one at a time.
public final class SaveStore: @unchecked Sendable {
    public let baseDirectory: URL
    public let writer: FileWriter

    let fileLock = NSLock()
    /// The ticket of each game's last write. Guarded by `fileLock`.
    private var written: [UUID: SaveTicket] = [:]
    /// Towns deleted by this store, which take no more writes: a game still
    /// held would otherwise save one back. Guarded by `fileLock`.
    var deleted: Set<UUID> = []
    /// Towns just opened, and the file each was read from, until it is kept as
    /// the start of the session. Guarded by `fileLock`.
    var startsToKeep: [UUID: URL] = [:]
    /// Copies earlier saves, so that no save waits or fails for one.
    let upkeep = DispatchQueue(label: "citybuilder.earlier-saves", qos: .utility)
    /// Its own lock, so taking a ticket never waits for the disk.
    private let ticketLock = NSLock()
    private var issuedTickets: UInt64 = 0
    /// Scenarios of towns not saved yet; the save itself doesn't hold one.
    let scenarios = OSAllocatedUnfairLock<[UUID: String]>(initialState: [:])

    public init(
        baseDirectory: URL? = nil,
        platform: SavePlatform = .current,
        writer: FileWriter = AtomicDiskWriter()
    ) {
        self.baseDirectory = baseDirectory ?? Self.defaultDirectory(for: platform)
        self.writer = writer
    }

    public static func defaultDirectory(for platform: SavePlatform) -> URL {
        let root = FileManager.default.urls(for: platform.searchPathDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        return root
            .appendingPathComponent("Citybuilder", isDirectory: true)
            .appendingPathComponent("saves", isDirectory: true)
    }

    public func url(for gameID: UUID) -> URL {
        baseDirectory.appendingPathComponent("\(gameID.uuidString).json")
    }

    /// Take one with each snapshot that will be written.
    public func takeTicket() -> SaveTicket {
        ticketLock.withLock {
            issuedTickets += 1
            return SaveTicket(number: issuedTickets)
        }
    }

    /// Writes `gameID`'s save. Throws `unknownVersion` rather than replace a
    /// save from a newer app version. False when a snapshot taken after
    /// `ticket` is already on disk, and nothing was written.
    ///
    /// The save it replaces becomes the backup, but only when it still decodes
    /// and is from another tick, so neither a damaged file nor a second write
    /// of one moment replaces a good backup. A failed backup does not stop the
    /// save. A failed save leaves both files as they were.
    @discardableResult
    public func save(_ world: World, gameID: UUID, at date: Date = Date(), ticket: SaveTicket? = nil) throws -> Bool {
        try write(world, gameID: gameID, at: date, ticket: ticket)
    }

    /// The single backup of `gameID`'s save: the save before the latest one.
    public func backupURL(for gameID: UUID) -> URL {
        url(for: gameID).appendingPathExtension("bak")
    }

    /// The last damaged save of `gameID` that a later write replaced.
    public func damagedURL(for gameID: UUID) -> URL {
        url(for: gameID).appendingPathExtension("damaged")
    }

    /// An autosave is written like any other save.
    @discardableResult
    public func autosave(_ world: World, gameID: UUID, at date: Date = Date(), ticket: SaveTicket? = nil) throws -> Bool {
        try write(world, gameID: gameID, at: date, ticket: ticket)
    }

    /// Puts a downloaded save in `gameID`'s place, dated `date`, and keeps the
    /// save it replaces as the backup. `expected` is the digest of the save the
    /// caller decided to replace, nil for none. False, with nothing written,
    /// when another save is there by now or the town was deleted.
    func replace(gameID: UUID, with data: Data, expecting expected: String?, dated date: Date) throws -> Bool {
        let ticket = takeTicket()
        return try fileLock.withLock {
            let target = url(for: gameID)
            let previous = writer.exists(at: target) ? try writer.read(from: target) : nil
            guard !deleted.contains(gameID), previous.map(Self.digest) == expected else { return false }
            if let previous {
                try refuseNewerVersion(previous)
                // Before the write, so that a stop or a full disk leaves this
                // save in place or beside it. A clone needs no room.
                let decodes = (try? decode(previous)) != nil
                try writer.copy(target, to: decodes ? backupURL(for: gameID) : damagedURL(for: gameID))
            }
            try writer.write(data, to: target)
            written[gameID] = ticket
            try? FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: target.path)
            return true
        }
    }

    /// Identifies a save by its contents.
    static func digest(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    /// Nil when there is no save that can be read.
    func digest(gameID: UUID) -> String? {
        fileLock.withLock { (try? writer.read(from: url(for: gameID))).map(Self.digest) }
    }

    private func write(_ world: World, gameID: UUID, at date: Date, ticket: SaveTicket?) throws -> Bool {
        let ticket = ticket ?? takeTicket()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        do {
            let data = try encoder.encode(SaveFile(world: world, writtenAt: date))
            return try fileLock.withLock {
                if deleted.contains(gameID) { return false }
                if let last = written[gameID], ticket < last { return false }
                let target = url(for: gameID)
                // Before the file it is read from is replaced.
                copySessionStart(gameID: gameID)
                var backup: Data?
                if writer.exists(at: target) {
                    // A save that cannot be read might be a newer one, so this throws.
                    let previous = try writer.read(from: target)
                    let previousTick = try tick(of: previous)
                    if previousTick == nil {
                        // Kept before the write replaces it.
                        try writeMakingRoom(previous, to: damagedURL(for: gameID))
                    } else if previousTick != world.tickCount {
                        backup = previous
                    }
                }
                try writeMakingRoom(data, to: target)
                written[gameID] = ticket
                // Only now: a failed save must leave the older backup.
                if let backup { try? writer.write(backup, to: backupURL(for: gameID)) }
                noteSaved(world, gameID: gameID)
                // A lost town neither adds a checkpoint nor drops one.
                if !world.isLost { keepCheckpoint(gameID: gameID, writtenAt: date) }
                return true
            }
        } catch let error as SaveError {
            throw error
        } catch {
            throw SaveError.ioFailed(reason: "\(error)")
        }
    }

    /// The tick of a save that decodes, nil for a damaged one. Throws when it
    /// comes from a newer app version.
    private func tick(of data: Data) throws -> UInt64? {
        do {
            return try decode(data).tickCount
        } catch {
            try refuseNewerVersion(data)
            return nil
        }
    }

    private func refuseNewerVersion(_ data: Data) throws {
        guard let version = try? JSONDecoder().decode(VersionPeek.self, from: data).version,
              version > SaveFile.currentVersion
        else { return }
        throw SaveError.unknownVersion(version)
    }

    public func load(gameID: UUID) throws -> World {
        try loadReportingSource(gameID: gameID).world
    }

    /// Loads `gameID`'s save. When the save is missing or does not decode and a
    /// backup exists, the backup is loaded instead; the save's own error is
    /// thrown when the backup fails too. A save of an unknown version, or one
    /// that is there but cannot be read, throws at once: it may be fine, and an
    /// older town opened in its place would end up written over it.
    public func loadReportingSource(gameID: UUID) throws -> LoadedSave {
        try fileLock.withLock {
            let target = url(for: gameID)
            do {
                return try LoadedSave(world: decode(contents(of: target)), source: .save)
            } catch let error as SaveError {
                if case .unknownVersion = error { throw error }
                if case .ioFailed = error, writer.exists(at: target) { throw error }
                let backup = backupURL(for: gameID)
                guard writer.exists(at: backup),
                      let data = try? contents(of: backup),
                      let world = try? decode(data)
                else { throw error }
                Logger(subsystem: "com.cedricziel.citybuilder", category: "SaveStore")
                    .error("Loaded the backup of \(gameID, privacy: .public): \(error.description, privacy: .public)")
                let date = try? JSONDecoder().decode(DatePeek.self, from: data).writtenAt
                return LoadedSave(world: world, source: .backup(writtenAt: date))
            }
        }
    }

    private func contents(of url: URL) throws -> Data {
        do {
            return try writer.read(from: url)
        } catch {
            throw SaveError.ioFailed(reason: "\(error)")
        }
    }

    private struct VersionPeek: Decodable { let version: Int }
    private struct DatePeek: Decodable { let writtenAt: Date }

    /// Decode + validate + migrate. Public so CloudKit syncs can feed a
    /// remote-fetched payload through the same gate.
    public func decode(_ data: Data) throws -> World {
        // Peek at the version field without decoding the whole file so
        // unknown future versions fail fast.
        let peek: VersionPeek
        do {
            peek = try JSONDecoder().decode(VersionPeek.self, from: data)
        } catch {
            throw SaveError.integrityFailed(reason: "missing version field")
        }
        if peek.version <= 0 || peek.version > SaveFile.currentVersion {
            throw SaveError.unknownVersion(peek.version)
        }
        // Run the migration pipeline if the file is older than current.
        // Equal versions skip migration entirely (spec: v2 save bypasses
        // migration).
        let payload: Data
        if peek.version < SaveFile.currentVersion {
            do {
                payload = try migrationRegistry.migrate(
                    payload: data, toVersion: SaveFile.currentVersion
                )
            } catch let error as SaveError {
                throw error
            } catch {
                throw SaveError.integrityFailed(reason: "migration failed: \(error)")
            }
        } else {
            payload = data
        }
        let file: SaveFile
        do {
            file = try JSONDecoder().decode(SaveFile.self, from: payload)
        } catch {
            throw SaveError.integrityFailed(reason: "\(error)")
        }
        try validate(file.world)
        return file.world
    }

    /// Migration pipeline applied to pre-current-version payloads.
    /// Public-but-internal-by-default so tests can inject a counting
    /// wrapper around `Migration_v1_to_v2` without touching disk.
    public var migrationRegistry: MigrationRegistry = .init()

    private func validate(_ world: World) throws {
        guard world.mapWidth >= 0, world.mapHeight >= 0 else {
            throw SaveError.integrityFailed(reason: "negative map dimensions")
        }
        guard world.terrainGrid.count == world.mapWidth * world.mapHeight else {
            throw SaveError.integrityFailed(reason: "terrain grid size mismatch")
        }
        for (coord, _) in world.occupiedTiles {
            guard coord.x >= 0, coord.x < world.mapWidth,
                  coord.y >= 0, coord.y < world.mapHeight
            else {
                throw SaveError.integrityFailed(reason: "occupied tile out of bounds")
            }
        }
        guard world.decorations?.coveredTiles.allSatisfy(world.contains) ?? true else {
            throw SaveError.integrityFailed(reason: "decoration out of bounds")
        }
    }

    public func exists(gameID: UUID) -> Bool {
        writer.exists(at: url(for: gameID))
    }

    /// Drops every ticket taken so far for `gameID`, so a write that was
    /// requested before now does nothing.
    public func retire(gameID: UUID) {
        fileLock.withLock { written[gameID] = takeTicket() }
    }

    /// Lets a town whose deletion sync has settled be downloaded again.
    func revive(gameID: UUID) {
        fileLock.withLock { _ = deleted.remove(gameID) }
    }

    /// Removes every file of a town. The save goes last, so after a failure
    /// the town is still listed and can be deleted again, and it keeps its
    /// details.
    public func delete(gameID: UUID) throws {
        retire(gameID: gameID)
        try fileLock.withLock {
            startsToKeep[gameID] = nil
            let info = infoURL(for: gameID)
            let details = try? writer.read(from: info)
            do {
                let files = earlierFiles(of: gameID)
                    + [backupURL(for: gameID), damagedURL(for: gameID), info, url(for: gameID)]
                for file in files where writer.exists(at: file) {
                    try writer.remove(at: file)
                }
            } catch {
                // The town stays, so its name and origin do too.
                if let details, !writer.exists(at: info) { try? writer.write(details, to: info) }
                throw error
            }
            deleted.insert(gameID)
            try? writer.remove(at: earlierFolder(for: gameID))
        }
    }
}
