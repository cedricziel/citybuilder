import Foundation
import Testing

/// The rule of CityUI's `TapSafeControlsTests` for this package's views, which show in a running
/// game: a system segmented picker or switch loses taps there (#785). It lives here so that a
/// change to these sources runs it without CityUI's tests.
@Suite("Audio controls in a running game keep their taps")
struct AudioTapSafeControlsTests {
    private static let sources = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().appendingPathComponent("../../Sources").standardized

    private static func files(containing needles: [String]) throws -> Set<String> {
        var found: Set<String> = []
        var scanned = 0
        let enumerator = try #require(FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil))
        for case let file as URL in enumerator where file.pathExtension == "swift" {
            scanned += 1
            let source = try String(contentsOf: file, encoding: .utf8)
            if needles.contains(where: source.contains) { found.insert(file.lastPathComponent) }
        }
        // A wrong path would find nothing and pass.
        try #require(scanned > 0)
        return found
    }

    @Test func noSegmentedPickers() throws {
        let users = try Self.files(containing: [
            "pickerStyle(.segmented)", "SegmentedPickerStyle", "UISegmentedControl"
        ])
        #expect(users == [], "use CityUI's SegmentRow where the game is running (#785)")
    }

    @Test func switchesAreListed() throws {
        let users = try Self.files(containing: ["Toggle("])
        // Settings, which CityUI's `settingsSheet` styles with `tapSafeSwitches()`.
        let allowed: Set = ["AudioSettingsView.swift"]
        #expect(users.subtracting(allowed) == [], "a switch shown in a running game needs tapSafeSwitches() (#785)")
    }
}
