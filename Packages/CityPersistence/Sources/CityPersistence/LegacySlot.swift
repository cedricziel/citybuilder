import Foundation
import os

public extension SaveStore {
    /// The one slot every game saved to before each had its own ID. Older
    /// builds still write it.
    static let legacyGameID = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!

    /// Renames the legacy save, and its backup, to a new ID, so that an older
    /// build writing the legacy slot again replaces no town. The file is
    /// never read, so its bytes and date stay. Returns the new ID, or nil
    /// when there is no legacy save or it can't be renamed.
    ///
    /// Not for Apple TV: iCloud holds a record with the legacy ID and would
    /// restore it.
    @discardableResult
    func adoptLegacySave() -> UUID? {
        let files = FileManager.default
        let legacy = url(for: Self.legacyGameID)
        guard files.fileExists(atPath: legacy.path) else { return nil }
        let gameID = UUID()
        let adopted = url(for: gameID)
        let backup = legacy.appendingPathExtension("bak")
        let adoptedBackup = adopted.appendingPathExtension("bak")
        do {
            // The backup goes first, so it can go back if the save can't follow.
            if files.fileExists(atPath: backup.path) { try files.moveItem(at: backup, to: adoptedBackup) }
            try files.moveItem(at: legacy, to: adopted)
        } catch {
            // Finds nothing to move when the backup never left.
            try? files.moveItem(at: adoptedBackup, to: backup)
            Logger(subsystem: "com.cedricziel.citybuilder", category: "LegacySlot")
                .error("Could not rename the legacy save: \(String(describing: error), privacy: .public)")
            return nil
        }
        return gameID
    }
}
