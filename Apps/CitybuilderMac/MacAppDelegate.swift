import AppKit
import CityShell

/// Quits with the game's window, and saves when it closes and at quit. These
/// hooks live here because the window's content is gone once it closes.
@MainActor
final class MacAppDelegate: NSObject, NSApplicationDelegate {
    var autosave: AutosaveHub?

    /// With Settings open, closing the game's window doesn't quit.
    func applicationDidFinishLaunching(_: Notification) {
        NotificationCenter.default.addObserver(
            self, selector: #selector(windowWillClose), name: NSWindow.willCloseNotification, object: nil
        )
    }

    @objc private func windowWillClose(_ notification: Notification) {
        // SwiftUI names the `Window("Citybuilder", id: "main")` window after its scene.
        guard (notification.object as? NSWindow)?.identifier?.rawValue.hasPrefix("main") == true else { return }
        autosave?.appLeftForeground()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_: NSApplication) -> Bool {
        true
    }

    func applicationWillTerminate(_: Notification) {
        autosave?.appLeftForeground()
    }
}
