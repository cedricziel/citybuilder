#if canImport(AppKit)
import AppKit
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// Spec `platform-shells`: "A callout button has a 44 point target". A target is the button's own frame:
// iOS takes no tap for a content shape that reaches past it. Text on the Mac is smaller than on iOS, so
// the labels here have more to make up than on a device.
// Both display scales are asked for by name: a layout rounds to whole points at 1x, as on a CI machine,
// and to halves at 2x.

private let canvas = CGSize(width: 800, height: 600)
private let plot = TileCoordinate(x: 6, y: 4)
private let scales: [CGFloat] = [1, 2]

private struct Footer: Equatable {
    var labels: [CGRect] = []
    var targets: [CGRect] = []
    /// A card without Details has two buttons.
    var hasDetails = true
}

private final class Recorder {
    var footer = Footer()
}

@MainActor
private func selection(_ kind: BuildingKind, _ state: BuildingState = .operational) -> GameSession {
    var (world, _) = marketStrip()
    let id = placeOperational(kind, at: plot, in: &world)
    world.buildings[id]?.state = state
    world.economy.balance = 10000
    let session = GameSession(world: world)
    session.selectedTile = plot
    return session
}

/// The selection's view model, with another Demolish title where the test asks for one.
@MainActor
private func inspector(_ session: GameSession, demolish: String?) -> InspectorViewModel {
    var model = session.inspector
    if let demolish { model.demolish = DemolishButton(title: demolish, isEnabled: true) }
    return model
}

/// A Demolish title long enough to put the button on a row of its own.
private let longTitle = "Demolish and many more of them"

/// The callout of the selection.
@MainActor
private func callout(
    _ session: GameSession, demolish: String?, minimum: CGFloat, scale: CGFloat, record: Recorder
) -> (NSHostingView<some View>, NSWindow) {
    let view = InspectorCalloutView(
        session: session, viewModel: inspector(session, demolish: demolish), tile: plot,
        layout: HUDMetrics.layout(for: canvas), showsMinimap: false, isExpanded: .constant(false)
    )
    .environment(\.calloutTouchMinimum, minimum)
    .environment(\.displayScale, scale)
    .overlayPreferenceValue(CalloutTouchFrames.self) { frames in
        GeometryReader { proxy in
            let footer = Footer(
                labels: frames.compactMap { $0.label.map { proxy[$0] } },
                targets: frames.map { proxy[$0.target] }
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
private func footer(
    _ kind: BuildingKind, _ state: BuildingState = .operational, demolish: String? = nil, minimum: CGFloat = 44,
    scale: CGFloat
) -> Footer {
    let record = Recorder()
    let session = selection(kind, state)
    _ = callout(session, demolish: demolish, minimum: minimum, scale: scale, record: record)
    var footer = record.footer
    footer.hasDetails = session.inspector.hasDetails
    return footer
}

/// Labels that share a line of the footer overlap in height, though one of two lines may sit off the
/// middle of its neighbour by the rounding.
private func rows(_ footer: Footer) -> Int {
    var rows: [ClosedRange<CGFloat>] = []
    for label in footer.labels.sorted(by: { $0.minY < $1.minY }) {
        if let last = rows.last, label.minY < last.upperBound {
            rows[rows.count - 1] = last.lowerBound ... max(last.upperBound, label.maxY)
        } else {
            rows.append(label.minY ... label.maxY)
        }
    }
    return rows.count
}

private func expectTargets(_ footer: Footer, demolishHeight: CGFloat = 44, _ what: String = "") {
    let heights: [CGFloat] = (footer.hasDetails ? [44] : []) + [demolishHeight]
    #expect(footer.targets.count == heights.count, "Details where there are any, and Demolish \(what)")
    for ((label, target), height) in zip(zip(footer.labels, footer.targets), heights) {
        #expect(target.width >= 44 && target.height >= height - 0.5, "\(what) \(target.size) around a label of \(label.size)")
        #expect(target.insetBy(dx: -0.5, dy: -0.5).contains(label), "\(what) \(target) misses its label \(label)")
    }
    for (index, target) in footer.targets.enumerated() {
        for other in footer.targets.dropFirst(index + 1) {
            #expect(!target.insetBy(dx: 0.5, dy: 0.5).intersects(other), "\(what) \(target) overlaps \(other)")
        }
    }
}

@MainActor
@Test("scenario: the footer in one row has 44 point targets", arguments: scales)
func footerRowTargets(scale: CGFloat) {
    let footer = footer(.house, scale: scale)
    #expect(rows(footer) == 1, "expected one row")
    expectTargets(footer)
}

@MainActor
@Test("scenario: a stacked footer has 44 point targets that don't overlap", arguments: scales)
func stackedFooterTargets(scale: CGFloat) {
    let footer = footer(.house, demolish: longTitle, scale: scale)
    #expect(rows(footer) == 2, "expected two rows")
    expectTargets(footer)
}

/// Every building the callout can show, standing, being built or on fire where it can burn.
private let cases: [(BuildingKind, BuildingState)] = BuildingKind.allCases.flatMap { kind in
    let states: [BuildingState] = [.operational, .constructing] + (World.isFlammable(kind) ? [.burning] : [])
    return states.map { (kind, $0) }
}

private func goesAtOnce(_ kind: BuildingKind, _ state: BuildingState) -> Bool {
    kind == .road || kind == .ruins || state == .burning
}

@MainActor
@Test("scenario: the callout's Demolish asks, but for roads, ruins and fires")
func demolishAsks() {
    for (kind, state) in cases {
        let session = selection(kind, state)
        let inspector = session.inspector
        let alone = inspector.commission == nil && inspector.exportPicker == nil && inspector.routeStartPort == nil
            && session.townMarket == nil && session.portHomeSection == nil
        session.demolishSelection()
        #expect((session.demolishRequest == nil) == goesAtOnce(kind, state), "\(kind) \(state)")
        // What lets such a Demolish reach up over the details.
        if goesAtOnce(kind, state) { #expect(alone, "\(kind) \(state) has a button above its footer") }
    }
}

@MainActor
@Test("scenario: a Demolish that does not ask takes no tap outside the card", arguments: scales)
func demolishAtOnceStaysInTheCard(scale: CGFloat) throws {
    var rowCounts: Set<Int> = []
    for (kind, state) in cases where goesAtOnce(kind, state) {
        let footer = footer(kind, state, scale: scale)
        rowCounts.insert(rows(footer))
        // Two rows leave it the card's padding and the gap between them.
        let height = rows(footer) == 1 ? 44 : (footer.labels.last?.height ?? 0) + 16
        expectTargets(footer, demolishHeight: height, "\(kind) \(state):")
        let label = try #require(footer.labels.last)
        let target = try #require(footer.targets.last)
        #expect(target.maxY <= label.maxY + InspectorCalloutLayout.padding.height + 0.5, "\(kind) \(state): \(target)")
    }
    // A long title stacks the footer, so both arrangements are covered. A burning house has Details.
    let stacked = footer(.house, .burning, demolish: longTitle, scale: scale)
    rowCounts.insert(rows(stacked))
    expectTargets(stacked, demolishHeight: (stacked.labels.last?.height ?? 0) + 16, "stacked fire:")
    let label = try #require(stacked.labels.last)
    let target = try #require(stacked.targets.last)
    #expect(target.maxY <= label.maxY + InspectorCalloutLayout.padding.height + 0.5, "stacked fire: \(target)")
    #expect(rowCounts == [1, 2])
}

/// Demolish titles a letter at a time, from seven short of the break to seven past it: beside
/// Details the footer takes its second row at 47.
private let aroundTheBreak = (40 ... 54).map { "A" + String(repeating: "i", count: $0) }

@MainActor
@Test("scenario: the larger targets don't change where the footer wraps", arguments: scales)
func targetsDoNotChangeTheWrap(scale: CGFloat) {
    var rowCounts: Set<Int> = []
    for title in aroundTheBreak {
        let plain = footer(.house, .burning, demolish: title, minimum: 0, scale: scale)
        let large = footer(.house, .burning, demolish: title, scale: scale)
        #expect(plain.labels == large.labels, "\(title)")
        rowCounts.insert(rows(large))
    }
    #expect(rowCounts == [1, 2], "the labels miss the break")
}

@MainActor
@Test("scenario: the larger targets leave the callout's look alone", arguments: scales)
func targetsDoNotChangeTheLook(scale: CGFloat) throws {
    func drawing(_ title: String, minimum: CGFloat) throws -> Data {
        let session = selection(.house, .burning)
        let (host, window) = callout(session, demolish: title, minimum: minimum, scale: scale, record: Recorder())
        defer { window.close() }
        let bitmap = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: bitmap)
        return try #require(bitmap.tiffRepresentation)
    }
    // One row, two rows and the ones about the break between them.
    for title in ["Demolish", "Demolish and more"] + aroundTheBreak {
        #expect(try drawing(title, minimum: 0) == drawing(title, minimum: 44), "\(title)")
    }
}

@MainActor
private func textSizeInCallout(under size: DynamicTypeSize) -> DynamicTypeSize? {
    var seen: DynamicTypeSize?
    let session = selection(.house)
    let view = InspectorCalloutView(
        session: session, viewModel: session.inspector, tile: plot, layout: HUDMetrics.layout(for: canvas),
        showsMinimap: false, isExpanded: .constant(false)
    )
    .overlayPreferenceValue(CalloutTouchFrames.self) { frames in
        Color.clear.onChange(of: frames.first?.typeSize, initial: true) { seen = frames.first?.typeSize }
    }
    .environment(\.dynamicTypeSize, size)
    .frame(width: canvas.width, height: canvas.height)
    let host = NSHostingView(rootView: view)
    host.frame = CGRect(origin: .zero, size: canvas)
    host.layoutSubtreeIfNeeded()
    RunLoop.current.run(until: Date().addingTimeInterval(0.1))
    return seen
}

/// The Mac draws text at one size whatever this asks for, so the size a footer button reads is what a test
/// here can hold.
@MainActor
@Test("scenario: the building card stays on screen at the largest text: it keeps the HUD's cap")
func calloutCapsItsTextSize() {
    #expect(textSizeInCallout(under: .accessibility5) == .accessibility1)
    #expect(textSizeInCallout(under: .large) == .large)
}

/// The portrait screens of the small and the regular iPhone.
private let phones = [CGSize(width: 375, height: 667), CGSize(width: 402, height: 874)]

/// The footer's targets on a phone at the largest text size, in the callout's own coordinates.
@MainActor
private func phoneTargets(_ session: GameSession, on screen: CGSize) -> [CGRect] {
    let record = Recorder()
    let view = InspectorCalloutView(
        session: session, viewModel: session.inspector, tile: plot, layout: HUDLayout.make(size: screen, idiom: .phone),
        showsMinimap: false, isExpanded: .constant(false)
    )
    .environment(\.dynamicTypeSize, .accessibility5)
    .overlayPreferenceValue(CalloutTouchFrames.self) { frames in
        GeometryReader { proxy in
            let targets = frames.map { proxy[$0.target] }
            Color.clear.onChange(of: targets, initial: true) { record.footer.targets = targets }
        }
    }
    .frame(width: screen.width, height: screen.height)
    let host = NSHostingView(rootView: view)
    host.frame = CGRect(origin: .zero, size: screen)
    host.layoutSubtreeIfNeeded()
    // The callout places itself once it has measured its size.
    RunLoop.current.run(until: Date().addingTimeInterval(0.1))
    host.layoutSubtreeIfNeeded()
    return record.footer.targets
}

@MainActor
@Test(
    "scenario: the building card stays on screen at the largest text: its footer on a phone",
    arguments: [BuildingKind.house, .lumberjackHut], [Language.en, .de]
)
func footerStaysOnScreen(kind: BuildingKind, language: Language) {
    Language.$scoped.withValue(language) {
        for screen in phones {
            let session = selection(kind, .operational)
            let targets = phoneTargets(session, on: screen)
            let buttons = session.inspector.hasDetails ? 2 : 1
            #expect(targets.count == buttons, "Details where there are any, and Demolish \(screen)")
            for target in targets {
                #expect(CGRect(origin: .zero, size: screen).contains(target), "\(target) leaves \(screen)")
            }
        }
    }
}
#endif
