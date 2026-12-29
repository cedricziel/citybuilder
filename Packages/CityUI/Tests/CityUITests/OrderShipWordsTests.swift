#if canImport(AppKit)
import AppKit
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// Spec: `platform-shells` / Orders by ship name the player's own ship, An accepted order by ship says what to do.

private let plan = #"Plan a route under "Ships & islands": load food in your port, unload it in Kestrel."#
private let rivalPort = EntityID(raw: 7000)
private let ownShip = EntityID(raw: 9001)

/// A board with one offer or order of 50 food from the neighbour.
@MainActor
private func shipSession(
    state: OrderState = .accepted, ships: Int = 1, routed: Int = 0, change: (inout World) -> Void = { _ in }
) -> GameSession {
    return boardSession([order(1, issuer: .rival(1), good: .food, quantity: 50, state: state)]) { world in
        world.rivals = [RivalTown(
            id: 1, name: "Kestrel", islandID: 0, culture: .mediterranean, colour: .azure, age: world.age,
            treasury: 100, townCenterID: rivalPort, ai: RivalAIState()
        )]
        world.buildings[rivalPort] = Building(
            id: rivalPort, kind: .port, anchor: TileCoordinate(x: 1, y: 1), state: .operational, owner: .rival(1)
        )
        for index in 0 ..< ships {
            let id = EntityID(raw: ownShip.raw + UInt32(index))
            let route = index < routed ? RouteID(raw: 8000 + UInt32(index)) : nil
            world.ships[id] = Ship(
                id: id, position: Fixed2D(TileCoordinate(x: 12, y: 2)), heading: .zero, routeID: route,
                waypointIdx: 0, cargo: [:], state: .idle, shipClass: .default
            )
            if let route {
                world.routes[route] = Route(id: route, waypoints: [], manifest: [:], speed: .zero, state: .active)
            }
        }
        change(&world)
    }
}

/// Makes the first ship's route unload `good` at the neighbour's port.
private func unload(_ good: Good, in world: inout World) {
    world.routes[RouteID(raw: 8000)]?.manifest = [rivalPort: [.unloadUpTo(good: good, qty: 40)]]
}

@MainActor
struct OrderShipWordsTests {
    private func card(_ session: GameSession) -> OrdersBoardModel.Card {
        session.ordersBoard.cards[0]
    }

    @Test("scenario: the card of a neighbour's offer")
    func offer() {
        let card = card(shipSession(state: .offered))
        #expect(card.status.hasPrefix("With your own ship to Kestrel. Offer ends with "))
        #expect(card.shipNote == nil)
    }

    @Test("scenario: the words lead to route planning")
    func wordsLeadToRoutePlanning() throws {
        let session = shipSession()
        session.toggleOrdersBoard()
        let plan = try #require(session.routePlanner(for: card(session)))
        plan()
        #expect(!session.isOrdersPresented)
        #expect(session.routeAuthoring != nil)
    }

    @Test("words that ask for no route lead nowhere")
    func nothingToPlan() {
        let offer = shipSession(state: .offered)
        #expect(offer.routePlanner(for: card(offer)) == nil)
        let routed = shipSession(routed: 1) { unload(.food, in: &$0) }
        #expect(routed.routePlanner(for: card(routed)) == nil)
        // No ship and no port: there is nothing to plan with yet.
        let ashore = shipSession(ships: 0)
        #expect(ashore.routePlanner(for: card(ashore)) == nil)
    }

    @Test("the words take no more room as a button", arguments: Language.shipped)
    func theButtonTakesNoMoreRoom(language: Language) {
        Language.$scoped.withValue(language) {
            let text = GameText.string("orders.planRoute", "food", "Kestrel")
            let plain = wrappedHeight(OrderShipNote(text: text), width: 300, .large)
            #expect(wrappedHeight(OrderShipNote(text: text, plan: {}), width: 300, .large) == plain)
        }
    }

    /// Where the card's ship words are, and the area that takes a finger for them.
    private struct Words {
        var label = CGRect.zero
        var target = CGRect.zero
    }

    /// What the card stands on: the system's sheet, light or dark, or a phone's parchment.
    enum Ground: CaseIterable {
        case light, dark, paper
    }

    /// The order card with 44 point touch targets, as on an iPhone.
    private func layOut(_ session: GameSession, on ground: Ground = .light) -> (NSWindow, () -> [Words]) {
        let dark = ground == .dark
        let colour = switch ground {
        case .light: Color.white
        case .dark: Color(red: 0.11, green: 0.11, blue: 0.118)
        case .paper: Parchment.paper
        }
        final class Record { var words: [Words] = [] }
        let record = Record()
        let view = OrderCardView(card: card(session), session: session, isTV: false)
            .overlayPreferenceValue(CalloutTouchFrames.self) { frames in
                GeometryReader { proxy in
                    let laidOut = frames.map { frame in
                        Words(label: frame.label.map { proxy[$0] } ?? .zero, target: proxy[frame.target])
                    }
                    Color.clear.onChange(of: laidOut.map { [$0.label, $0.target] }, initial: true) { record.words = laidOut }
                }
            }
            .environment(\.calloutTouchMinimum, 44)
            .frame(width: 300)
            // As `sheetPaper` sets them on a phone.
            .foregroundStyle(ground == .paper ? AnyShapeStyle(Parchment.ink) : AnyShapeStyle(.primary))
            .environment(\.isOnSheetPaper, ground == .paper)
            .background(colour)
            .environment(\.colorScheme, dark ? .dark : .light)
        let host = NSHostingView(rootView: AnyView(view))
        host.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        host.frame = CGRect(origin: .zero, size: host.fittingSize)
        let window = testWindow(contentRect: host.frame)
        window.contentView = host
        window.orderFront(nil)
        host.layoutSubtreeIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        return (window, { record.words })
    }

    @Test("scenario: the words take a finger on 44 points", .closesWindows)
    func theWordsTakeAFinger() throws {
        let session = shipSession()
        session.toggleOrdersBoard()
        let (window, words) = layOut(session)
        let found = try #require(words().first)
        #expect(words().count == 1 && found.target.height >= 44, "\(found)")
        // The buttons stand below the words, so the reach takes nothing from theirs.
        #expect(found.target.maxY <= found.label.maxY + 0.5, "\(found)")
        // Above the words, where only the reach of the button is.
        try click(CGPoint(x: found.target.midX, y: found.target.minY + 3), in: window)
        #expect(session.routeAuthoring != nil)
    }

    /// WCAG's relative luminance.
    private func luminance(_ colour: NSColor) -> CGFloat {
        let srgb = colour.usingColorSpace(.sRGB) ?? colour
        let linear = [srgb.redComponent, srgb.greenComponent, srgb.blueComponent]
            .map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
    }

    @Test("the words can be read on the card", .closesWindows, arguments: Ground.allCases)
    func theWordsCanBeRead(ground: Ground) throws {
        let dark = ground == .dark
        let (window, words) = layOut(shipSession(), on: ground)
        let host = try #require(window.contentView)
        let label = try #require(words().first).label
        let bitmap = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: bitmap)
        let scale = CGFloat(bitmap.pixelsWide) / host.bounds.width
        var found: [CGFloat] = []
        // Past the ferry, which is no text.
        for x in stride(from: (label.minX + 24) * scale, to: label.maxX * scale, by: 1) {
            for y in stride(from: label.minY * scale, to: label.maxY * scale, by: 1) {
                if let colour = bitmap.colorAt(x: Int(x), y: Int(y)) { found.append(luminance(colour)) }
            }
        }
        // Most of the words' frame is the card; their strokes are what differs most from it.
        let card = found.sorted()[found.count / 2]
        let strokes = try #require(dark ? found.max() : found.min())
        let contrast = (max(card, strokes) + 0.05) / (min(card, strokes) + 0.05)
        print("contrast \(ground): \(contrast)")
        #expect(contrast >= 4.5)
    }

    @Test("scenario: a free ship")
    func freeShip() {
        #expect(card(shipSession()).shipNote == plan)
    }

    @Test("scenario: the only ship brings hops home")
    func onlyShipBusy() {
        #expect(card(shipSession(routed: 1)).shipNote == plan + " Your ship is busy. A shipyard builds another.")
    }

    @Test("with several ships, all of them are busy")
    func allShipsBusy() {
        let note = card(shipSession(ships: 2, routed: 2)).shipNote
        #expect(note == plan + " All your ships are busy. A shipyard builds another.")
        #expect(card(shipSession(ships: 2, routed: 1)).shipNote == plan)
    }

    @Test("the settlers' ship is not a free ship")
    func settlersShip() {
        let session = shipSession(ships: 2, routed: 1) { world in
            world.islandGame = IslandGame(colonyIslandID: nil)
            world.islandGame?.voyage = SettlerVoyage(islandID: 1, shipID: EntityID(raw: ownShip.raw + 1), paid: 8000)
        }
        #expect(card(session).shipNote == plan + " Your ship is busy. A shipyard builds another.")
    }

    @Test("without a ship nothing is said to be busy")
    func noShip() {
        #expect(card(shipSession(ships: 0)).shipNote == plan)
    }

    @Test("scenario: the route is planned")
    func routePlanned() {
        let session = shipSession(routed: 1) { unload(.food, in: &$0) }
        #expect(card(session).shipNote == "Your route brings food to Kestrel.")
    }

    @Test("a route that unloads something else, or has no ship, brings nothing")
    func otherRoutes() {
        let wood = shipSession(routed: 1) { unload(.wood, in: &$0) }
        #expect(card(wood).shipNote?.hasPrefix(plan) == true)
        let shipless = shipSession(routed: 1) { world in
            unload(.food, in: &world)
            world.ships[ownShip]?.routeID = nil
        }
        #expect(card(shipless).shipNote == plan)
    }

    @Test("an order for the crown has no ship's words")
    func crown() {
        let session = boardSession([order(1, state: .accepted)])
        #expect(card(session).shipNote == nil)
        #expect(card(session).shipRoom == nil)
    }

    private func height(of session: GameSession, width: CGFloat) -> CGFloat {
        OrderCardViewTests().height(of: card(session), in: session, width: width)
    }

    /// The narrow width stacks the buttons, as the largest text sizes do.
    @Test("scenario: accepting moves no card", arguments: [CGFloat(268), 150], [0, 1])
    func acceptingMovesNoCard(width: CGFloat, routed: Int) {
        let offer = height(of: shipSession(state: .offered, routed: routed), width: width)
        #expect(height(of: shipSession(routed: routed), width: width) == offer)
        let planned = shipSession(routed: 1) { unload(.food, in: &$0) }
        #expect(height(of: planned, width: width) == offer)
    }

    private func wrappedHeight(_ view: some View, width: CGFloat, _ typeSize: DynamicTypeSize) -> CGFloat {
        NSHostingView(
            rootView: view.dynamicTypeSize(typeSize).frame(width: width).fixedSize(horizontal: false, vertical: true)
        ).fittingSize.height
    }

    /// The largest text only changes the layout here: macOS does not grow its fonts.
    @Test(
        "the ship's words are whole on a small phone, and accepting moves no card there",
        arguments: Language.shipped, [DynamicTypeSize.large, .accessibility5]
    )
    func wholeOnASmallPhone(language: Language, typeSize: DynamicTypeSize) throws {
        try Language.$scoped.withValue(language) {
            // 16 points outside the card on each side of a 320 or 375 point screen, 12 inside it.
            for width: CGFloat in [288, 343] {
                let offered = shipSession(state: .offered, ships: 2)
                let offer = wrappedHeight(
                    OrderCardView(card: card(offered), session: offered, isTV: false), width: width, typeSize
                )
                let sessions = [shipSession(ships: 2, routed: 2), shipSession(routed: 1) { unload(.food, in: &$0) }]
                for session in sessions {
                    let accepted = card(session)
                    let note = try #require(accepted.shipNote)
                    let noteHeight = wrappedHeight(OrderShipNote(text: note), width: width - 24, typeSize)
                    let statusHeight = wrappedHeight(Text(accepted.status).font(.caption), width: width - 24, typeSize)
                    let tall = wrappedHeight(OrderCardView(card: accepted, session: session, isTV: false), width: width, typeSize)
                    #expect(tall == offer)
                    #expect(tall >= noteHeight + statusHeight)
                    let short = wrappedHeight(ShortOrderCardView(card: accepted, session: session), width: width, typeSize)
                    #expect(short >= noteHeight)
                }
            }
        }
    }
}
#endif
