import Foundation
import Testing

/// Package tests run on macOS without touches, so this reads the sources instead: where the game
/// is running, a system segmented picker or switch loses taps (#785). CityAudio's sources are
/// checked by its own `AudioTapSafeControlsTests`.
@Suite("Controls in a running game keep their taps")
struct TapSafeControlsTests {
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

    @Test func segmentedPickersAreOurOwnRow() throws {
        let users = try Self.files(containing: [
            "pickerStyle(.segmented)", "SegmentedPickerStyle", "UISegmentedControl"
        ])
        // The other two are shown from the title screen, where no game is running.
        let allowed: Set = ["TapSafeControls.swift", "NewGameDialogView.swift", "ChapterSelectView.swift"]
        #expect(users.subtracting(allowed) == [], "use SegmentRow where the game is running (#785)")
    }

    @Test func switchesAreListed() throws {
        let users = try Self.files(containing: ["Toggle("])
        let allowed: Set = [
            // Settings, which `settingsSheet` styles with `tapSafeSwitches()`.
            "PerfOverlay.swift",
            // Title screen only.
            "NewGameDialogView.swift",
            // A button that only reads as a switch to VoiceOver.
            "RegularDeliveryRow.swift",
            "TapSafeControls.swift"
        ]
        #expect(users.subtracting(allowed) == [], "a switch shown in a running game needs tapSafeSwitches() (#785)")
    }
}
