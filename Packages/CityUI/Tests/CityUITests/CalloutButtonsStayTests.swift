#if canImport(AppKit)
import AppKit
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// Spec `platform-shells`: "A warning does not move the callout's buttons". A house's shortage warning
// comes and goes with deliveries while the card is open.

private let plot = TileCoordinate(x: 6, y: 4)

/// An iPhone, upright or on its side, with its safe area.
struct CalloutPhone: CustomTestStringConvertible, Sendable {
    let name: String
    let size: CGSize
    let top: CGFloat
    let side: CGFloat
    let bottom: CGFloat

    var testDescription: String {
        name
    }

    var insets: NSEdgeInsets {
        NSEdgeInsets(top: top, left: side, bottom: bottom, right: side)
    }

    static let all = [
        CalloutPhone(name: "SE", size: CGSize(width: 375, height: 667), top: 20, side: 0, bottom: 0),
        CalloutPhone(name: "iPhone 17", size: CGSize(width: 402, height: 874), top: 62, side: 0, bottom: 34),
        CalloutPhone(name: "iPhone 17 sideways", size: CGSize(width: 874, height: 402), top: 0, side: 62, bottom: 21),
        CalloutPhone(name: "SE sideways", size: CGSize(width: 667, height: 375), top: 0, side: 0, bottom: 0)
    ]
}

final class CalloutRecord {
    var targets: [CGRect] = []
    /// The buttons as drawn, in the order of `targets`.
    var labels: [CGRect] = []
    var card = CGRect.zero
}

/// Where the real message banner stands: so far under the screen's top, or over its bottom.
enum CalloutBanner: Equatable {
    case top(CGFloat), bottom(CGFloat)
    /// From the top, its lower edge this far down the screen.
    case ending(CGFloat)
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
struct CalloutHost {
    let session: GameSession
    let size: CGSize
    let record = CalloutRecord()
    let host: NSHostingView<AnyView>
    let window: NSWindow

    var isExpanded: Bool
    let scale: CGFloat

    /// A phone's layout and safe area, where the test asks for one.
    let layout: HUDLayout
    /// The screen inside its safe area, which the hosted view gets as its frame.
    let safeSize: CGSize
    /// The title of a button beside Details, long enough to put Demolish on a row of its own.
    var action: String?
    /// The tile whose card this is.
    let tile: TileCoordinate

    init(size: CGSize, row: Double, isExpanded: Bool, scale: CGFloat, phone: NSEdgeInsets? = nil) {
        var (world, _) = marketStrip()
        placeOperational(.house, at: plot, residents: 8, in: &world)
        // Camera rows move the house up and down the screen.
        world.camera.centerX = Double(plot.x) + row
        world.camera.centerY = Double(plot.y) + row
        let session = GameSession(world: world)
        session.selectedTile = plot
        self.init(session: session, size: size, isExpanded: isExpanded, scale: scale, phone: phone)
    }

    /// A card of `session`'s selection.
    init(session: GameSession, size: CGSize, isExpanded: Bool, scale: CGFloat, phone: NSEdgeInsets?) {
        layout = phone == nil ? HUDMetrics.layout(for: size) : HUDLayout.make(size: size, idiom: .phone)
        self.session = session
        tile = session.selectedTile ?? plot
        self.isExpanded = isExpanded
        self.scale = scale
        self.size = size
        safeSize = CGSize(
            width: size.width - (phone.map { $0.left + $0.right } ?? 0),
            height: size.height - (phone.map { $0.top + $0.bottom } ?? 0)
        )
        host = NSHostingView(rootView: AnyView(EmptyView()))
        host.frame = CGRect(origin: .zero, size: size)
        host.appearance = NSAppearance(named: .aqua)
        window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        if let phone { host.additionalSafeAreaInsets = phone }
    }

    /// Where the footer's buttons are, on screen, with this issue and banner.
    func buttons(issue: BuildingIssue?, banner: CalloutBanner? = nil) -> [CGRect] {
        let callout = InspectorCalloutView(
            session: session, viewModel: model(issue: issue), tile: tile,
            layout: layout, showsMinimap: true, isExpanded: .constant(isExpanded)
        ) {
            if let action { Button(action) {} }
        }
        .overlayPreferenceValue(CalloutTouchFrames.self) { frames in
            GeometryReader { proxy in
                let targets = frames.map { proxy[$0.target] }
                let labels = frames.compactMap { $0.label.map { proxy[$0] } }
                Color.clear.onChange(of: targets, initial: true) {
                    record.targets = targets
                    record.labels = labels
                }
            }
            // In screen coordinates, as the banner is measured.
            .ignoresSafeArea()
        }
        .overlayPreferenceValue(CalloutCardFrame.self) { anchor in
            GeometryReader { proxy in
                let frame = anchor.map { proxy[$0] } ?? .zero
                Color.clear.onChange(of: frame, initial: true) { record.card = frame }
            }
            .ignoresSafeArea()
        }
        let view = ZStack {
            callout
            VStack {
                if case let .bottom(inset) = banner {
                    Spacer()
                    held.bannerStandsAlongBottom().padding(.bottom, inset)
                } else if case let .top(inset) = banner {
                    held.padding(.top, inset)
                    Spacer()
                } else if case let .ending(height) = banner {
                    held.frame(height: height, alignment: .bottom)
                    Spacer()
                }
            }
            .ignoresSafeArea()
        }
        .recordingHUDMeasurements(in: session.hud)
        .environment(\.displayScale, scale)
        // A finger needs 44 points, which the Mac running the test doesn't ask for.
        .environment(\.calloutTouchMinimum, layout.isPhone ? 44 : CalloutTouchArea.platformMinimum)
        .frame(width: safeSize.width, height: safeSize.height)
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

    private func model(issue: BuildingIssue?) -> InspectorViewModel {
        tile == plot ? house(issue: issue, in: session) : session.inspector
    }

    /// The card that holds the game, the tallest banner there is.
    private var held: some View {
        SessionBannerView(banner: SessionBanner(
            title: GameText.string("banner.autosaveFailed.title"),
            description: GameText.string("banner.autosaveFailed.unsavedText")
        )) {}
    }
}

private let short = BuildingIssue.runningShort(.tools, intervals: 1, grace: 3)

/// The callout's free area with the minimap showing, and the guide and event chips where the session has them.
@MainActor
private func freeArea(
    _ size: CGSize, of session: GameSession? = nil, insets: EdgeInsets = EdgeInsets(), layout: HUDLayout? = nil
) -> CGRect {
    let layout = layout ?? HUDMetrics.layout(for: size)
    return InspectorCalloutLayout.freeArea(
        size: size, insets: insets, layout: layout, showsMinimap: true, showsFirstSteps: session?.guideCard != nil,
        leadingChipsHeight: session?.hud.eventChip == nil ? 0 : EventChipLayout.height(layout: layout),
        calloutWidth: InspectorCalloutLayout.width(for: layout.idiom)
    )
}

/// The buttons stay, but for a card above its house: that never moves down to make room, so there a
/// warning moves them by the room it lacks.
@MainActor
private func expectButtonsStay(_ card: CalloutHost, _ issues: [BuildingIssue?], _ what: String) throws {
    let opened = card.buttons(issue: issues[0])
    try #require(opened.count >= 2, "\(what): Details and Demolish, got \(opened)")
    let openedCard = card.record.card
    let house = PlacementHUDLayout.viewPoint(forTile: plot, camera: card.session.world.camera, viewSize: card.size)
    // A card with no side that fits stands over its house, and counts as above it.
    let isAbove = openedCard.midY < house.y && (openedCard.minX ... openedCard.maxX).contains(house.x) || openedCard.contains(house)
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
                let fed = CalloutHost(size: size, row: row, isExpanded: isExpanded, scale: scale)
                try expectButtonsStay(fed, [nil, short, nil, short], "opened fed, \(what)")
                let warned = CalloutHost(size: size, row: row, isExpanded: isExpanded, scale: scale)
                try expectButtonsStay(warned, [short, nil, short], "opened warned, \(what)")
            }
        }
    }
}

@MainActor
@Test("scenario: the card still follows its building when the camera moves")
func heldCardFollowsTheCamera() {
    let size = CGSize(width: 1180, height: 820)
    let card = CalloutHost(size: size, row: 0, isExpanded: false, scale: 2)
    let before = card.buttons(issue: nil)
    card.session.updateCamera { $0.centerX += 2 }
    let moved = card.buttons(issue: nil)
    let fresh = CalloutHost(size: size, row: 0, isExpanded: false, scale: 2)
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
        let card = CalloutHost(size: size, row: 0, isExpanded: false, scale: 2)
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

private let upright = CalloutPhone.all.filter { $0.size.width < $0.size.height }

/// Rows move the house up and down the screen.
private let rows = [-4.0, 4]

@MainActor
private func card(on phone: CalloutPhone, row: Double, isExpanded: Bool) -> CalloutHost {
    CalloutHost(size: phone.size, row: row, isExpanded: isExpanded, scale: 2, phone: phone.insets)
}

/// The top banner stands under the top bar and the First steps capsule.
func topBanner(_ phone: CalloutPhone) -> CalloutBanner {
    .top(phone.top + 120)
}

@MainActor
@Test("scenario: a message banner comes and goes without moving the callout's buttons", arguments: CalloutPhone.all, [false, true])
func bannerLeavesTheButtons(phone: CalloutPhone, isExpanded: Bool) throws {
    try Language.$scoped.withValue(.de) {
        for row in rows {
            for issue in [nil, short] {
                let what = "row \(row), warned \(issue != nil)"
                let card = card(on: phone, row: row, isExpanded: isExpanded)
                let opened = card.buttons(issue: issue)
                try #require(opened.count >= 2, "\(what): Details and Demolish, got \(opened)")
                #expect(card.buttons(issue: issue, banner: topBanner(phone)) == opened, "\(what), banner up")
                let banner = try #require(card.session.hud.messageBanner?.frame, "\(what): no banner")
                let footer = try #require(card.record.labels.map(\.minY).min())
                #expect(banner.maxY <= footer, "\(what): banner to \(banner.maxY) over the footer at \(footer)")
                #expect(card.buttons(issue: issue) == opened, "\(what), banner gone")
            }
        }
    }
}

@MainActor
@Test("scenario: a card opened under a banner keeps its buttons when the banner leaves", arguments: CalloutPhone.all, [false, true])
func openedUnderABannerStays(phone: CalloutPhone, isExpanded: Bool) {
    for row in rows {
        let card = card(on: phone, row: row, isExpanded: isExpanded)
        let opened = card.buttons(issue: nil, banner: topBanner(phone))
        #expect(card.buttons(issue: nil) == opened, "row \(row)")
    }
}

@MainActor
@Test("scenario: Details opened with or without a banner up keeps its buttons as the banner comes and goes", arguments: CalloutPhone.all)
func detailsToggledAroundABannerStay(phone: CalloutPhone) throws {
    try Language.$scoped.withValue(.de) {
        for row in rows {
            for bannerUp in [false, true] {
                let what = "row \(row), opened under a banner \(bannerUp)"
                var card = card(on: phone, row: row, isExpanded: false)
                let banner = bannerUp ? topBanner(phone) : nil
                _ = card.buttons(issue: nil, banner: banner)
                card.isExpanded = true
                let opened = card.buttons(issue: nil, banner: banner)
                try #require(opened.count >= 2, "\(what): Less and Demolish, got \(opened)")
                #expect(card.buttons(issue: nil, banner: bannerUp ? nil : topBanner(phone)) == opened, "\(what)")
                #expect(card.buttons(issue: nil, banner: banner) == opened, "\(what), and back")
            }
        }
    }
}

/// A warning moves the buttons only by what neither the room above the card nor its list can give.
@MainActor
@Test("scenario: a warning on a phone moves the buttons only where nothing can give", arguments: CalloutPhone.all, [false, true])
func warningTakesFromTheList(phone: CalloutPhone, isExpanded: Bool) throws {
    try Language.$scoped.withValue(.de) {
        for row in rows {
            let closed = card(on: phone, row: row, isExpanded: false)
            _ = closed.buttons(issue: nil)
            let closedHeight = closed.record.card.height
            _ = closed.buttons(issue: short)
            let grown = closed.record.card.height - closedHeight
            let open = card(on: phone, row: row, isExpanded: isExpanded)
            let opened = open.buttons(issue: nil)
            try #require(opened.count >= 2)
            let area = freeArea(
                phone.size, of: open.session,
                insets: EdgeInsets(top: phone.top, leading: phone.side, bottom: phone.bottom, trailing: phone.side), layout: open.layout
            )
            let spare = max(0, open.record.card.minY - area.minY)
            // A short screen scrolls the header with the list, so there all of it can give.
            let give: CGFloat = if area.height < InspectorCalloutLayout.unscrolledHeight {
                grown
            } else {
                isExpanded ? max(0, open.record.card.height - closedHeight - InspectorCalloutLayout.minListHeight) : 0
            }
            let lacking = max(0, grown - spare - give)
            let warned = open.buttons(issue: short)
            for (button, before) in zip(warned, opened) {
                #expect(
                    abs(button.minY - before.minY - lacking) <= 1,
                    "row \(row): \(button.minY) after \(before.minY), lacking \(lacking)"
                )
            }
            #expect(open.buttons(issue: nil) == opened, "row \(row), warning gone")
        }
    }
}

/// A bottom banner moves the card up; the finger that was on another button must not meet Demolish.
@MainActor
@Test("scenario: a bottom banner moves the card up and never covers its buttons", arguments: upright, [false, true])
func bottomBannerMovesTheFooterUp(phone: CalloutPhone, wraps: Bool) throws {
    try Language.$scoped.withValue(.de) {
        let measure = card(on: phone, row: 0, isExpanded: false)
        _ = measure.buttons(issue: nil, banner: .bottom(0))
        let height = try #require(measure.session.hud.messageBanner?.frame).height
        var reached = 0
        for isExpanded in [false, true] {
            for row in stride(from: -4.0, through: 4, by: 2) {
                var card = card(on: phone, row: row, isExpanded: isExpanded)
                card.action = wraps ? "Alle Aktionen für dieses Gebäude" : "Aktionen"
                let opened = card.buttons(issue: nil)
                try #require(opened.count == 3, "row \(row): \(opened)")
                let others = Array(card.record.labels.dropLast())
                let footer = try #require(card.record.labels.map(\.maxY).max())
                // A banner along the bottom only reaches a footer that stands low.
                guard footer > phone.size.height * 0.65 else { continue }
                for overlap in [CGFloat(8), 40] {
                    let what = "expanded \(isExpanded), row \(row), overlap \(overlap)"
                    reached += 1
                    let moved = card.buttons(issue: nil, banner: .bottom(phone.size.height - (footer - overlap) - height))
                    let frame = try #require(card.session.hud.messageBanner?.frame)
                    let demolish = try #require(moved.last)
                    #expect(!others.contains(where: demolish.intersects), "\(what): Demolish at \(demolish), buttons were at \(others)")
                    let after = try #require(card.record.labels.map(\.maxY).max())
                    #expect(after <= frame.minY, "\(what): footer to \(after), banner at \(frame.minY)")
                    #expect(card.buttons(issue: nil) == opened, "\(what), banner gone")
                }
            }
        }
        #expect(reached > 0, "no card stood where the banner does")
    }
}

/// A card's footer at 450, in a free area from 100 to 700.
func calloutHeldRoom(under banner: CGRect, keepsList: Bool = false) -> InspectorCalloutLayout.HeldRoom {
    let footer = InspectorCalloutLayout.HeldFooter(
        frame: CGRect(x: 0, y: 400, width: 264, height: 50), wraps: false, touchMinimum: 44
    )
    return InspectorCalloutLayout.heldRoom(
        under: footer, banner: SessionBannerFrame(frame: banner),
        open: CGRect(x: 0, y: 100, width: 386, height: 600), clearOfBanner: CGRect(x: 0, y: 436, width: 386, height: 264),
        keepsList: keepsList
    )
}

@Test("scenario: a banner from above that reaches the footer is cleared like any panel")
func aTallBannerMovesTheCardDown() {
    let above = calloutHeldRoom(under: CGRect(x: 0, y: 120, width: 386, height: 80))
    #expect(above.area.minY == 100)
    #expect(above.maxHeight == 450 - (200 + MinimapLayout.gap))
    let tall = calloutHeldRoom(under: CGRect(x: 0, y: 120, width: 386, height: 310))
    #expect(tall.area == CGRect(x: 0, y: 436, width: 386, height: 264))
    #expect(!tall.keepsBottom)
}
#endif
