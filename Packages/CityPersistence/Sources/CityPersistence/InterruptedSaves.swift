import Foundation
import os

public extension SaveStore {
    /// Builds up to 0.2.13 removed a save before renaming `<id>.json.tmp` over
    /// it, so a process killed in between left only the temporary file. Renames
    /// each such file back when it decodes. An existing save is never
    /// replaced. Call before `adoptLegacySave`.
    func recoverInterruptedSaves() {
        let files = FileManager.default
        let entries = (try? files.contentsOfDirectory(at: baseDirectory, includingPropertiesForKeys: nil)) ?? []
        for temporary in entries where temporary.pathExtension == "tmp" {
            let save = temporary.deletingPathExtension()
            guard save.pathExtension == "json",
                  UUID(uuidString: save.deletingPathExtension().lastPathComponent) != nil,
                  !files.fileExists(atPath: save.path),
                  let data = try? Data(contentsOf: temporary),
                  (try? decode(data)) != nil
            else { continue }
            do {
                // A move fails rather than replace a file.
                try files.moveItem(at: temporary, to: save)
            } catch {
                Logger(subsystem: "com.cedricziel.citybuilder", category: "InterruptedSaves")
                    .error("Could not restore an interrupted save: \(String(describing: error), privacy: .public)")
            }
        }
    }
}
