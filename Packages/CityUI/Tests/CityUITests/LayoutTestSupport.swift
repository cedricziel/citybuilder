#if canImport(AppKit)
import AppKit
import SwiftUI
import Testing

/// `KEEP_CARD_SHOTS=<folder>` writes what the test laid out, to look at.
@MainActor
func keepShot(_ host: NSHostingView<AnyView>, _ name: String) {
    guard let folder = ProcessInfo.processInfo.environment["KEEP_CARD_SHOTS"],
          let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds)
    else { return }
    host.cacheDisplay(in: host.bounds, to: bitmap)
    try? bitmap.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: folder).appendingPathComponent("\(name).png"))
}

/// A click at `point`, counted from the window's top left. It reaches only a window in the window list.
@MainActor
func click(_ point: CGPoint, in window: NSWindow) throws {
    let content = try #require(window.contentView)
    for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
        let event = try #require(NSEvent.mouseEvent(
            with: type, location: NSPoint(x: point.x, y: content.bounds.height - point.y), modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
            eventNumber: 0, clickCount: 1, pressure: type == .leftMouseDown ? 1 : 0
        ))
        window.sendEvent(event)
    }
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
}
#endif
