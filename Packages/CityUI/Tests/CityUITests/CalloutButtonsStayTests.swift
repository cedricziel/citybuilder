#if canImport(AppKit)
import AppKit
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// Spec `platform-shells`: "A warning does not move the callout's buttons". A house's shortage warning
// comes and goes with deliveries while the card is open.

private let plot = TileCoordinate(x: 6, y: 4)

private final class Recorder {
    var targets: [CGRect] = []
}

@MainActor
private func house(issue: BuildingIssue?, in session: GameSession) -> InspectorViewModel {
    var population = HousePopulation()
    population.tier = .merchants
    population.population = 8
    let snapshot = session.world.snapshot()
    let id = snapshot.occupiedTiles[plot]!
    let fed = withHousePopulations(snapshot, [id: population])
    let shown = issue.map { withBuildingIssues(fed, [id: $0]) } ?? fed
    return InspectorViewModel.make(from: shown, tile: plot, buildings: shown.buildings)
}

/// A hosted house callout whose lines can change while it stays open.
@MainActor
private struct Card {
    let session: GameSession
    let size: CGSize
    let record = Recorder()
    let host: NSHostingView<AnyView>
    let window: NSWindow

    let isExpanded: Bool
    let scale: CGFloat

    init(size: CGSize, row: Int, isExpanded: Bool, scale: CGFloat) {
        self.isExpanded = isExpanded
        self.scale = scale
        var (world, _) = marketStrip()
        placeOperational(.house, at: plot, residents: 8, in: &world)
        // Camera rows move the house up and down the screen.
        world.camera.centerX = Double(plot.x + row)
        world.camera.centerY = Double(plot.y + row)
        session = GameSession(world: world)
        session.selectedTile = plot
        self.size = size
        host = NSHostingView(rootView: AnyView(EmptyView()))
        host.frame = CGRect(origin: .zero, size: size)
        host.appearance = NSAppearance(named: .aqua)
        window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
    }

    /// Where the footer's buttons are, on screen, with this issue.
    func buttons(issue: BuildingIssue?) -> [CGRect] {
        let view = InspectorCalloutView(
            session: session, viewModel: house(issue: issue, in: session), tile: plot,
            layout: HUDMetrics.layout(for: size), showsMinimap: true, isExpanded: .constant(isExpanded)
        ) { EmptyView() }
            .overlayPreferenceValue(CalloutTouchFrames.self) { frames in
                GeometryReader { proxy in
                    let targets = frames.map { proxy[$0.target] }
                    Color.clear.onChange(of: targets, initial: true) { record.targets = targets }
                }
            }
            .environment(\.displayScale, scale)
            .frame(width: size.width, height: size.height)
        host.rootView = AnyView(view)
        // The callout measures itself, then places itself: until the buttons rest.
        var before: [CGRect] = []
        for turn in 0 ..< 40 {
            host.layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.03))
            if turn > 2, record.targets == before { break }
            before = record.targets
        }
        return record.targets
    }
}

private let short = BuildingIssue.runningShort(.tools, intervals: 1, grace: 3)

@MainActor
private func expectButtonsStay(_ card: Card, _ issues: [BuildingIssue?], _ what: String) throws {
    let opened = card.buttons(issue: issues[0])
    try #require(opened.count >= 2, "\(what): Details and Demolish, got \(opened)")
    for issue in issues.dropFirst() {
        let after = card.buttons(issue: issue)
        #expect(after == opened, "\(what): \(after.map(\.minY)) after \(opened.map(\.minY))")
    }
}

@MainActor
@Test("scenario: a warning comes and goes without moving the callout's buttons", arguments: [
    CGSize(width: 667, height: 375), CGSize(width: 375, height: 667), CGSize(width: 1180, height: 820),
    CGSize(width: 820, height: 1180)
], [CGFloat(1), 2])
func warningKeepsTheButtons(size: CGSize, scale: CGFloat) throws {
    // German: the longest warnings.
    try Language.$scoped.withValue(.de) {
        // Rows move the house up and down the screen, to both edges.
        for row in [-14, 0, 14] {
            for isExpanded in [false, true] {
                let what = "row \(row), expanded \(isExpanded)"
                let fed = Card(size: size, row: row, isExpanded: isExpanded, scale: scale)
                try expectButtonsStay(fed, [nil, short, nil, short], "opened fed, \(what)")
                let warned = Card(size: size, row: row, isExpanded: isExpanded, scale: scale)
                try expectButtonsStay(warned, [short, nil, short], "opened warned, \(what)")
            }
        }
    }
}

@MainActor
@Test("scenario: the card still follows its building when the camera moves")
func heldCardFollowsTheCamera() {
    let size = CGSize(width: 1180, height: 820)
    let card = Card(size: size, row: 0, isExpanded: false, scale: 2)
    let before = card.buttons(issue: nil)
    card.session.updateCamera { $0.centerX += 2 }
    let moved = card.buttons(issue: nil)
    let fresh = Card(size: size, row: 0, isExpanded: false, scale: 2)
    fresh.session.updateCamera { $0.centerX += 2 }
    #expect(moved != before)
    #expect(moved == fresh.buttons(issue: nil))
}
#endif
