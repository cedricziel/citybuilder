import Foundation
import Testing

/// No test builds the app targets, so this reads them: each shell must go through `AutosaveHub`.
@Suite("App shells use the shared save wiring")
struct ShellWiringTests {
    private static let apps = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().appendingPathComponent("../../../../Apps").standardized

    private func source(_ path: String) throws -> String {
        try String(contentsOf: Self.apps.appendingPathComponent(path), encoding: .utf8)
    }

    @Test(arguments: [
        "CitybuilderiOS/CitybuilderiOSApp.swift",
        "CitybuilderMac/CitybuilderMacApp.swift",
        "CitybuilderTV/CitybuilderTVApp.swift"
    ])
    func shell(path: String) throws {
        let source = try source(path)
        for wiring in [
            "AutosaveHub(",
            "saveStore: autosave.titleStore",
            "sessionFactory: autosave.sessionFactory",
            "autosave.pauseMenu(",
            "autosave.scenePhaseChanged(phase)"
        ] {
            #expect(source.contains(wiring), "\(path) lost \(wiring)")
        }
        // Saving or listing saves by hand would skip the town's own ID.
        for bypass in [
            ".save(",
            ".autosave(",
            "SaveStoreFacade",
            "legacyGameID",
            "PauseMenuConfig(",
            "adoptLegacySave",
            "recoverInterrupted",
            "appLeftForeground"
        ] {
            #expect(!source.contains(bypass), "\(path) has \(bypass)")
        }
    }

    @Test("the Mac saves when its window closes and at quit, and Apple TV leaves autosave off")
    func platformRules() throws {
        let delegate = try source("CitybuilderMac/MacAppDelegate.swift")
        #expect(delegate.contains("willCloseNotification"))
        #expect(delegate.components(separatedBy: "autosave?.appLeftForeground()").count == 3)
        #expect(try source("CitybuilderTV/CitybuilderTVApp.swift").contains("isEnabled: false"))
    }
}
