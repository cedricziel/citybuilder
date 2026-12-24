import CityCore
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

/// Save/load store. Resolves paths under the platform's save directory,
/// writes atomically, validates integrity on load, and applies forward
/// migrations. Reads and writes of the save files run one at a time.
public final class SaveStore: @unchecked Sendable {
    public let baseDirectory: URL
    public let writer: FileWriter

    private let fileLock = NSLock()
    /// The ticket of each game's last write. Guarded by `fileLock`.
    private var written: [UUID: SaveTicket] = [:]
    /// Its own lock, so taking a ticket never waits for the disk.
    private let ticketLock = NSLock()
    private var issuedTickets: UInt64 = 0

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
    @discardableResult
    public func save(_ world: World, gameID: UUID, at date: Date = Date(), ticket: SaveTicket? = nil) throws -> Bool {
        try write(world, gameID: gameID, at: date, ticket: ticket, keepingBackup: false)
    }

    /// The single backup of `gameID`'s save: the autosave before the latest one.
    public func backupURL(for gameID: UUID) -> URL {
        url(for: gameID).appendingPathExtension("bak")
    }

    /// Writes an autosave. The save it replaces becomes the backup, but only
    /// when it still decodes and is from another tick, so neither a damaged
    /// file nor a second write of one moment replaces a good backup. A failed
    /// backup does not stop the save. A failed save leaves both files as they
    /// were. Otherwise like `save`.
    @discardableResult
    public func autosave(_ world: World, gameID: UUID, at date: Date = Date(), ticket: SaveTicket? = nil) throws -> Bool {
        try write(world, gameID: gameID, at: date, ticket: ticket, keepingBackup: true)
    }

    /// Writes an already encoded save, such as an iCloud copy, over
    /// `gameID`'s, under the same rules as `save`.
    func replace(gameID: UUID, with data: Data) throws {
        let ticket = takeTicket()
        try fileLock.withLock {
            let target = url(for: gameID)
            if writer.exists(at: target) {
                try refuseNewerVersion(writer.read(from: target))
            }
            try writer.write(data, to: target)
            written[gameID] = ticket
        }
    }

    private func write(_ world: World, gameID: UUID, at date: Date, ticket: SaveTicket?, keepingBackup: Bool) throws -> Bool {
        let ticket = ticket ?? takeTicket()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        do {
            let data = try encoder.encode(SaveFile(world: world, writtenAt: date))
            return try fileLock.withLock {
                if let last = written[gameID], ticket < last { return false }
                let target = url(for: gameID)
                var backup: Data?
                if writer.exists(at: target) {
                    // A save that cannot be read might be a newer one, so this throws.
                    let previous = try writer.read(from: target)
                    if keepingBackup {
                        backup = try backupCandidate(previous, replacedAt: world.tickCount)
                    } else {
                        try refuseNewerVersion(previous)
                    }
                }
                try writer.write(data, to: target)
                written[gameID] = ticket
                // Only now: a failed save must leave the older backup.
                if let backup { try? writer.write(backup, to: backupURL(for: gameID)) }
                return true
            }
        } catch let error as SaveError {
            throw error
        } catch {
            throw SaveError.ioFailed(reason: "\(error)")
        }
    }

    /// `previous` when it should become the backup: it decodes and is from
    /// another tick than the save replacing it. Throws when it comes from a
    /// newer app version.
    private func backupCandidate(_ previous: Data, replacedAt tick: UInt64) throws -> Data? {
        do {
            return try decode(previous).tickCount == tick ? nil : previous
        } catch {
            try refuseNewerVersion(previous)
            return nil
        }
    }

    private func refuseNewerVersion(_ data: Data) throws {
        guard let version = try? JSONDecoder().decode(VersionPeek.self, from: data).version,
              version > SaveFile.currentVersion
        else { return }
        throw SaveError.unknownVersion(version)
    }

    /// Loads `gameID`'s save. When the save is missing or does not decode and a
    /// backup exists, the backup is loaded instead; the save's own error is
    /// thrown when the backup fails too. A save of an unknown version, or one
    /// that is there but cannot be read, throws at once: it may be fine, and an
    /// older town opened in its place would end up written over it.
    public func load(gameID: UUID) throws -> World {
        try fileLock.withLock {
            let target = url(for: gameID)
            do {
                return try loadFile(at: target)
            } catch let error as SaveError {
                if case .unknownVersion = error { throw error }
                if case .ioFailed = error, writer.exists(at: target) { throw error }
                let backup = backupURL(for: gameID)
                guard writer.exists(at: backup), let world = try? loadFile(at: backup) else { throw error }
                Logger(subsystem: "com.cedricziel.citybuilder", category: "SaveStore")
                    .error("Loaded the backup of \(gameID, privacy: .public): \(error.description, privacy: .public)")
                return world
            }
        }
    }

    private func loadFile(at url: URL) throws -> World {
        let data: Data
        do {
            data = try writer.read(from: url)
        } catch {
            throw SaveError.ioFailed(reason: "\(error)")
        }
        return try decode(data)
    }

    private struct VersionPeek: Decodable { let version: Int }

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
    }

    public func exists(gameID: UUID) -> Bool {
        writer.exists(at: url(for: gameID))
    }

    public func delete(gameID: UUID) throws {
        try fileLock.withLock {
            let target = url(for: gameID)
            let backup = backupURL(for: gameID)
            if writer.exists(at: backup) { try? writer.remove(at: backup) }
            guard writer.exists(at: target) else { return }
            try writer.remove(at: target)
        }
    }
}
