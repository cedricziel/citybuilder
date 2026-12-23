import AppKit

/// Quits with the game's window, and saves on the way out. These hooks live
/// here because the window's content is gone once the window closes.
@MainActor
final class MacAppDelegate: NSObject, NSApplicationDelegate {
    var autosave: AutosaveHub?

    func applicationShouldTerminateAfterLastWindowClosed(_: NSApplication) -> Bool {
        true
    }

    func applicationWillTerminate(_: Notification) {
        autosave?.appLeftForeground()
    }
}
