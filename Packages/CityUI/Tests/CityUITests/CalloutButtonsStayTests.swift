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
    var card = CGRect.zero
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

    init(size: CGSize, row: Double, isExpanded: Bool, scale: CGFloat) {
        self.isExpanded = isExpanded
        self.scale = scale
        var (world, _) = marketStrip()
        placeOperational(.house, at: plot, residents: 8, in: &world)
        // Camera rows move the house up and down the screen.
        world.camera.centerX = Double(plot.x) + row
        world.camera.centerY = Double(plot.y) + row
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
            .overlayPreferenceValue(CalloutCardFrame.self) { anchor in
                GeometryReader { proxy in
                    let frame = anchor.map { proxy[$0] } ?? .zero
                    Color.clear.onChange(of: frame, initial: true) { record.card = frame }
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

/// The callout's free area with the minimap showing, and the guide and event chips where the session has them.
@MainActor
private func freeArea(_ size: CGSize, of session: GameSession? = nil) -> CGRect {
    let layout = HUDMetrics.layout(for: size)
    return InspectorCalloutLayout.freeArea(
        size: size, insets: EdgeInsets(), layout: layout, showsMinimap: true, showsFirstSteps: session?.guideCard != nil,
        leadingChipsHeight: session?.hud.eventChip == nil ? 0 : EventChipLayout.height(layout: layout),
        calloutWidth: InspectorCalloutLayout.width(for: layout.idiom)
    )
}

/// The buttons stay, but for a card above its house: that never moves down to make room, so there a
/// warning moves them by the room it lacks.
@MainActor
private func expectButtonsStay(_ card: Card, _ issues: [BuildingIssue?], _ what: String) throws {
    let opened = card.buttons(issue: issues[0])
    try #require(opened.count >= 2, "\(what): Details and Demolish, got \(opened)")
    let openedCard = card.record.card
    let house = PlacementHUDLayout.viewPoint(forTile: plot, camera: card.session.world.camera, viewSize: card.size)
    let isAbove = openedCard.midY < house.y && (openedCard.minX ... openedCard.maxX).contains(house.x)
    let spare = openedCard.minY - freeArea(card.size, of: card.session).minY
    for issue in issues.dropFirst() {
        let after = card.buttons(issue: issue)
        let lacking = isAbove ? max(0, card.record.card.height - openedCard.height - spare) : 0
        for (button, before) in zip(after, opened) {
            #expect(abs(button.minY - before.minY - lacking) <= 0.5, "\(what): \(button.minY) after \(before.minY), lacking \(lacking)")
        }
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
        for row in [-14.0, 0, 14] {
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

/// The card's place for a house centered at `anchor`, as the view asks for it.
@MainActor
private func placed(
    anchor: CGPoint, card: CGSize, size: CGSize, roomAbove: CGFloat
) -> CGRect {
    let place = InspectorCalloutLayout.place(
        anchor: anchor, buildingHalfSize: CGSize(width: 32, height: 16), calloutSize: card, bounds: freeArea(size),
        placement: HUDMetrics.layout(for: size).placement, roomAbove: roomAbove
    )
    return CGRect(origin: place.origin, size: card)
}

private func overlap(_ first: CGRect, _ second: CGRect) -> CGFloat {
    let shared = first.intersection(second)
    return shared.isNull ? 0 : shared.width * shared.height
}

@MainActor
@Test("scenario: a card never covers more of its building than without the room above it", arguments: [
    CGSize(width: 402, height: 874), CGSize(width: 874, height: 402), CGSize(width: 375, height: 667),
    CGSize(width: 667, height: 375)
])
func roomCoversNoMoreOfTheBuilding(size: CGSize) {
    var covered: [String] = []
    for issue in [nil, short] {
        // The card's own size, measured once; the house then moves down the screen.
        let card = Card(size: size, row: 0, isExpanded: false, scale: 2)
        _ = card.buttons(issue: issue)
        let measured = card.record.card.size
        #expect(measured.height > 100, "\(measured)")
        let roomAbove = InspectorCalloutLayout.roomAbove(house(issue: issue, in: card.session))
        for x in [40, size.width / 2, size.width - 40] {
            for y in stride(from: 0, through: size.height, by: 2) {
                let house = CGRect(x: x - 32, y: y - 56, width: 64, height: 72)
                let anchor = CGPoint(x: x, y: y)
                let now = overlap(placed(anchor: anchor, card: measured, size: size, roomAbove: roomAbove), house)
                let plain = overlap(placed(anchor: anchor, card: measured, size: size, roomAbove: 0), house)
                if now > plain + 1 {
                    covered.append("house at \(Int(x)), \(Int(y)), warned \(issue != nil)")
                }
            }
        }
    }
    #expect(covered.isEmpty, "\(covered.count) places, first \(covered.prefix(4))")
}

/// The tester's iPhone 17: the free area starts under the first steps, at 175.
private let testersArea = CGRect(x: 8, y: 175, width: 386, height: 575)

private func testersPlace(house: CGFloat, height: CGFloat, roomAbove: CGFloat) -> (origin: CGPoint, side: InspectorCalloutLayout.Side) {
    InspectorCalloutLayout.place(
        anchor: CGPoint(x: 140, y: house), buildingHalfSize: CGSize(width: 32, height: 16),
        calloutSize: CGSize(width: 264, height: height), bounds: testersArea, placement: .bottomDock, roomAbove: roomAbove
    )
}

@MainActor
@Test("scenario: a card that already warns opens in its place above the house")
func warnedCardKeepsNoRoom() {
    var (world, _) = marketStrip()
    placeOperational(.house, at: plot, residents: 8, in: &world)
    let session = GameSession(world: world)
    let room = InspectorCalloutLayout.roomAbove(house(issue: short, in: session))
    let placed = testersPlace(house: 475, height: 272, roomAbove: room)
    #expect(placed.side == .above)
    #expect(placed.origin.y == testersPlace(house: 475, height: 272, roomAbove: 0).origin.y, "at \(placed.origin.y)")
}

@MainActor
@Test("scenario: the room above never moves a card down onto its house")
func roomNeverPushesOntoTheHouse() {
    var (world, _) = marketStrip()
    placeOperational(.house, at: plot, residents: 8, in: &world)
    let session = GameSession(world: world)
    let room = InspectorCalloutLayout.roomAbove(house(issue: nil, in: session))
    #expect(room > 0)
    let placed = testersPlace(house: 500, height: 225, roomAbove: room)
    #expect(placed.side == .above)
    #expect(placed.origin.y == testersPlace(house: 500, height: 225, roomAbove: 0).origin.y, "at \(placed.origin.y)")
}
#endif
