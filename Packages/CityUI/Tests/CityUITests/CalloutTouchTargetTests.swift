#if canImport(AppKit)
import AppKit
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// Spec `platform-shells`: "A callout button has a 44 point target". Text on the Mac is smaller than on
// iOS, so the labels here have more to make up than on a device.

private let canvas = CGSize(width: 800, height: 600)
private let plot = TileCoordinate(x: 6, y: 4)

private struct Footer: Equatable {
    var labels: [CGRect] = []
    var targets: [CGRect] = []
}

private final class Recorder {
    var footer = Footer()
}

/// The callout of `kind`, with an Actions button standing in for the iOS one.
@MainActor
private func callout(
    _ kind: BuildingKind, actions: String, minimum: CGFloat, record: Recorder
) -> (NSHostingView<some View>, NSWindow) {
    var (world, _) = marketStrip()
    placeOperational(kind, at: plot, in: &world)
    world.economy.balance = 10000
    let session = GameSession(world: world)
    session.selectedTile = plot
    let view = InspectorCalloutView(
        session: session, viewModel: session.inspector, tile: plot, layout: HUDMetrics.layout(for: canvas),
        showsMinimap: false, isExpanded: .constant(false)
    ) { Button(actions) {} }
        .environment(\.calloutTouchMinimum, minimum)
        .overlayPreferenceValue(CalloutTouchAreas.self) { areas in
            GeometryReader { proxy in
                let footer = Footer(
                    labels: areas.map { proxy[$0.label] },
                    targets: areas.map { $0.shape.path(in: proxy[$0.label]).boundingRect }
                )
                Color.clear.onChange(of: footer.targets, initial: true) { record.footer = footer }
            }
        }
        .frame(width: canvas.width, height: canvas.height)
    let host = NSHostingView(rootView: view)
    host.frame = CGRect(origin: .zero, size: canvas)
    host.appearance = NSAppearance(named: .aqua)
    let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = host
    host.layoutSubtreeIfNeeded()
    // The callout places itself once it has measured its size.
    RunLoop.current.run(until: Date().addingTimeInterval(0.1))
    host.layoutSubtreeIfNeeded()
    return (host, window)
}

@MainActor
private func footer(_ kind: BuildingKind, actions: String) -> Footer {
    let record = Recorder()
    _ = callout(kind, actions: actions, minimum: 44, record: record)
    return record.footer
}

private func expectTargets(_ footer: Footer) {
    #expect(footer.targets.count == 3, "Details, Actions and Demolish")
    for (label, target) in zip(footer.labels, footer.targets) {
        #expect(target.width >= 44 && target.height >= 44, "\(target.size) around a label of \(label.size)")
        #expect(target.insetBy(dx: -0.5, dy: -0.5).contains(label), "\(target) misses its label \(label)")
    }
    for (index, target) in footer.targets.enumerated() {
        for other in footer.targets.dropFirst(index + 1) {
            #expect(!target.insetBy(dx: 0.5, dy: 0.5).intersects(other), "\(target) overlaps \(other)")
        }
    }
}

@MainActor
@Test("scenario: the footer in one row has 44 point targets")
func footerRowTargets() {
    let footer = footer(.house, actions: "Actions")
    #expect(Set(footer.labels.map { $0.midY.rounded() }).count == 1, "expected one row")
    expectTargets(footer)
}

@MainActor
@Test("scenario: a stacked footer has 44 point targets that don't overlap")
func stackedFooterTargets() {
    let footer = footer(.ruins, actions: "Actions and more")
    #expect(Set(footer.labels.map { $0.midY.rounded() }).count == 2, "expected two rows")
    expectTargets(footer)
}

@MainActor
@Test("scenario: the larger targets leave the callout's look alone")
func targetsDoNotChangeTheLook() throws {
    func drawing(minimum: CGFloat) throws -> Data {
        let (host, window) = callout(.ruins, actions: "Actions and more", minimum: minimum, record: Recorder())
        defer { window.close() }
        let bitmap = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: bitmap)
        return try #require(bitmap.tiffRepresentation)
    }
    #expect(try drawing(minimum: 0) == drawing(minimum: 44))
}
#endif
