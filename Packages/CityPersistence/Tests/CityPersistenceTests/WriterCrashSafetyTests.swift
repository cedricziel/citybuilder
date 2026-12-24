import Foundation
import os
import Testing
@testable import CityPersistence

@Test("a save exists at every instant while it is written again")
func saveNeverGoesMissingDuringAWrite() async throws {
    let folder = FileManager.default.temporaryDirectory
        .appendingPathComponent("citybuilder-writer-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: folder) }
    let url = folder.appendingPathComponent("save.json")
    let writer = AtomicDiskWriter()
    let data = Data(repeating: 0x20, count: 64 * 1024)
    try writer.write(data, to: url)

    let done = OSAllocatedUnfairLock(initialState: false)
    let watcher = Task.detached {
        var misses = 0
        while !done.withLock({ $0 }) {
            if !FileManager.default.fileExists(atPath: url.path) { misses += 1 }
        }
        return misses
    }
    for _ in 0 ..< 500 {
        try writer.write(data, to: url)
    }
    done.withLock { $0 = true }

    #expect(await watcher.value == 0)
}
