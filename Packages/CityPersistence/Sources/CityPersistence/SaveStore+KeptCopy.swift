import CityCore
import CryptoKit
import Foundation

/// A town changed both on this Apple TV and in iCloud is kept twice
/// (design D10 of `safe-town-saves`).
extension SaveStore {
    /// As long as a player's own name may be: `TownName.limit` in CityUI.
    static let nameLimit = 24

    /// Writes the save of `gameID` whose digest is `expected` as a town of its
    /// own, named after it, and returns that town's ID. Trying again reaches
    /// the same town. Nothing is replaced. Nil when that save is no longer
    /// there or doesn't decode, or the copy was deleted.
    func keepCopy(of gameID: UUID, expecting expected: String) throws -> UUID? {
        try fileLock.withLock {
            let original = url(for: gameID)
            let data = try writer.read(from: original)
            guard Self.digest(data) == expected, let world = try? decode(data) else { return nil }
            let copy = Self.copyID(of: gameID, digest: expected)
            guard !deleted.contains(copy) else { return nil }
            // A clone needs no room, and keeps the date Continue sorts by.
            if !writer.exists(at: url(for: copy)) { try writer.copy(original, to: url(for: copy)) }
            if storedInfo(gameID: copy) == nil, let stamp = stamp(gameID: copy) {
                var info = info(of: world, gameID: gameID, save: stamp)
                if let name = info.name {
                    info.name = Self.numbered(name, avoiding: takenNames())
                    info.defaultName = info.name ?? info.defaultName
                } else if info.origin == .freePlay {
                    // A scenario or chapter town is numbered where it is listed.
                    info.defaultName = Self.numbered(info.defaultName, avoiding: takenNames())
                }
                info.created += 1
                try writer.write(JSONEncoder().encode(info), to: infoURL(for: copy))
            }
            return copy
        }
    }

    /// `keepCopy(of:expecting:)` of the save as it is now, for the town being
    /// played.
    public func keepCopy(of gameID: UUID) throws -> UUID? {
        guard let digest = digest(gameID: gameID) else { return nil }
        return try keepCopy(of: gameID, expecting: digest)
    }

    /// Follows from the town and the save, so an interrupted conflict reaches
    /// the same town again.
    static func copyID(of gameID: UUID, digest: String) -> UUID {
        var bytes = Array(SHA256.hash(data: Data("\(gameID.uuidString)/\(digest)".utf8)))
        // The version and variant of a UUID made from a hash.
        bytes[6] = (bytes[6] & 0x0F) | 0x80
        bytes[8] = (bytes[8] & 0x3F) | 0x80
        return bytes.withUnsafeBytes { UUID(uuid: $0.loadUnaligned(as: uuid_t.self)) }
    }

    /// "Saltmere 2", or the next number that is free. A number this put there
    /// before gives way, so there is never "Saltmere 2 2".
    static func numbered(_ name: String, avoiding taken: Set<String>) -> String {
        var base = Substring(name)
        if let space = name.lastIndex(of: " "), let old = Int(name[name.index(after: space)...]), (2 ..< 50).contains(old) {
            base = name[..<space]
        }
        var number = 2
        while true {
            let suffix = " \(number)"
            let candidate = base.prefix(nameLimit - suffix.count).trimmingCharacters(in: .whitespaces) + suffix
            if !taken.contains(candidate) { return candidate }
            number += 1
        }
    }
}
