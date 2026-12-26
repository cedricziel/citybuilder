#if canImport(AppKit)
import AppKit
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// platform-shells / The market sheet on iPhone, A new season (openspec/changes/open-market-sheet).

final class Targets {
    var frames: [MarketTarget: CGRect] = [:]
    /// The card, or the panel in its place.
    var card: CGRect = .zero
    var route: [RouteTarget: CGRect] = [:]
}

/// A view hosted at a size, whose targets can be read again after the game moves on.
@MainActor
struct TargetHost {
    let record = Targets()
    let host: NSHostingView<AnyView>
    let window: NSWindow

    init(_ view: some View, size: CGSize) {
        let record = record
        let recorded = view
            .overlayPreferenceValue(MarketTargets.self) { anchors in
                GeometryReader { proxy in
                    let frames = anchors.mapValues { proxy[$0] }
                    Color.clear.onChange(of: frames, initial: true) { record.frames = frames }
                }
            }
            .overlayPreferenceValue(CalloutCardFrame.self) { anchor in
                GeometryReader { proxy in
                    let frame = anchor.map { proxy[$0] } ?? .zero
                    Color.clear.onChange(of: frame, initial: true) { record.card = frame }
                }
            }
            .overlayPreferenceValue(RouteTargets.self) { anchors in
                GeometryReader { proxy in
                    let frames = anchors.mapValues { proxy[$0] }
                    Color.clear.onChange(of: frames, initial: true) { record.route = frames }
                }
            }
            .frame(width: size.width, height: size.height)
        host = NSHostingView(rootView: AnyView(recorded))
        host.frame = CGRect(origin: .zero, size: size)
        window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
    }

    /// The sheet on the smallest phone.
    init(sheet session: GameSession, typeSize: DynamicTypeSize = .large) {
        self.init(MarketSheet(session: session).dynamicTypeSize(typeSize), size: CGSize(width: 375, height: 582))
    }

    func frames() -> [MarketTarget: CGRect] {
        for _ in 0 ..< 4 {
            host.layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.03))
        }
        return record.frames
    }
}

@MainActor
@Test("scenario: Targets on the smallest phone")
func everyMarketTargetIsBigEnough() throws {
    try Language.$scoped.withValue(.de) {
        let (session, _) = try beerWishSession()
        session.openMarket()
        let frames = TargetHost(sheet: session).frames()
        let wanted: [MarketTarget] = [
            .done, .row(.beer), .row(.wood), .amount(.one), .amount(.five), .amount(.max), .buy, .sell, .delivery, .otherGoods
        ]
        for target in wanted {
            let frame = try #require(frames[target], "no \(target)")
            #expect(frame.width >= 44 && frame.height >= 44, "\(target) is \(frame.size)")
        }
        for (target, frame) in frames {
            for (other, otherFrame) in frames where other != target {
                let overlap = frame.intersection(otherFrame)
                #expect(overlap.isNull || overlap.width < 0.5 || overlap.height < 0.5, "\(target) over \(other)")
            }
        }
    }
}

@MainActor
@Test("scenario: Largest text")
func largestTextStacksBuyAndSell() throws {
    let (session, _) = try beerWishSession()
    session.openMarket()
    let regular = TargetHost(sheet: session).frames()
    let buy = try #require(regular[.buy])
    #expect(buy.maxX < (regular[.sell]?.minX ?? 0), "side by side otherwise")
    let large = TargetHost(sheet: session, typeSize: .accessibility5).frames()
    #expect(try #require(large[.buy]).maxY <= (try #require(large[.sell])).minY)
}

@MainActor
@Test("The amounts stay on one line at the largest text, in German")
func theAmountsStayOnOneLine() throws {
    try Language.$scoped.withValue(.de) {
        let (session, _) = try beerWishSession()
        session.openMarket()
        // Callout at accessibility5 on a phone; the Mac ignores Dynamic Type.
        var metrics = MarketMetrics.regular
        metrics.amount = .system(size: 51, weight: .semibold)
        let sheet = MarketSheet(session: session).environment(\.marketMetrics, metrics).dynamicTypeSize(.accessibility5)
        let frames = TargetHost(sheet, size: CGSize(width: 350, height: 700)).frames()
        let one = try #require(frames[.amount(.one)])
        let max = try #require(frames[.amount(.max)])
        #expect(abs(max.height - one.height) < 1, "\(max.size) beside \(one.size)")
    }
}

@MainActor
@Test("scenario: What is left this season")
func anOpenGoodSaysWhatIsLeft() throws {
    let (session, _) = try marketSession()
    #expect(try marketRow(.wood, in: session).leftText == "This season: 10 left to buy, 20 to sell")
    #expect(try marketRow(.bread, in: session).leftText == "This season: 20 left to sell")
}

@MainActor
@Test("scenario: A good the market only buys")
func aGoodTheMarketOnlyBuysSaysSo() throws {
    let (session, _) = try marketSession()
    let bread = try marketRow(.bread, in: session)
    #expect(bread.block(.bought)?.text == "Not sold here")
}

@MainActor
@Test("scenario: A new season moves no row and no button")
func aNewSeasonMovesNothing() throws {
    try Language.$scoped.withValue(.de) {
        let (session, _) = try beerWishSession { world, _ in world.market.record(3, of: .beer, .bought) }
        session.openMarket()
        let sheet = TargetHost(sheet: session)
        let before = sheet.frames()
        for _ in 0 ..< Int(CalendarState.ticksPerSeason) where try marketRow(.beer, in: session).block(.bought) != nil {
            session.step()
        }
        #expect(try marketRow(.beer, in: session).block(.bought) == nil)
        #expect(sheet.frames() == before)
    }
}

/// The Market button's frame on the card of the selection.
@MainActor
private func marketButton(on session: GameSession, idiom: HUDIdiom) -> CGRect? {
    let size = idiom == .phone ? CGSize(width: 375, height: 667) : CGSize(width: 820, height: 1180)
    let layout = HUDLayout.make(size: size, idiom: idiom)
    session.adopt(layout)
    let card = InspectorCalloutView(
        session: session, viewModel: session.inspector, tile: session.selectedTile ?? TileCoordinate(x: 0, y: 0),
        layout: layout, showsMinimap: false, isExpanded: .constant(false)
    ) { EmptyView() }
    return TargetHost(card, size: size).frames()[.open]
}

@MainActor
@Test("scenario: The town center's card has a Market button")
func theCardOffersTheMarket() throws {
    let (phone, _) = try marketSession()
    let button = try #require(marketButton(on: phone, idiom: .phone))
    #expect(button.height >= 44)
    let (pad, _) = try marketSession()
    #expect(marketButton(on: pad, idiom: .pad) != nil)
    let (television, _) = try marketSession()
    #expect(marketButton(on: television, idiom: .tv) != nil)
    let (over, _) = try marketSession { world, _ in world.economy.gameOver = true }
    #expect(marketButton(on: over, idiom: .phone) != nil, "off, and says why")
}

@MainActor
@Test("scenario: The button names the wish")
func theButtonNamesTheWish() throws {
    let (wished, _) = try beerWishSession()
    #expect(MarketButton(session: wished).subtitle == "Your citizens want beer")
    let (plain, _) = try marketSession()
    #expect(MarketButton(session: plain).subtitle == nil)
}

@MainActor
@Test("scenario: Game over locks the market")
func theButtonSaysTheGameIsOver() throws {
    let (session, _) = try marketSession { world, _ in world.economy.gameOver = true }
    #expect(MarketButton(session: session).subtitle == "The game is over")
}

@MainActor
@Test("scenario: No market at a rival town center, on an iPhone")
func aRivalsCardHasNoMarketButton() throws {
    var world = World.newGame(layout: .archipelago, seed: 0, difficulty: .normal)
    world.economy.balance = 1000
    let rival = try #require(world.rival(1))
    let session = GameSession(world: world)
    session.selectedTile = try #require(world.buildings[rival.townCenterID]).anchor
    #expect(marketButton(on: session, idiom: .phone) == nil)
}

@MainActor
@Test("Esc closes an iPhone town center's card at once: it has no Details")
func escapeClosesTheTownCentersCard() throws {
    let (session, _) = try marketSession()
    session.adopt(HUDLayout.make(size: CGSize(width: 375, height: 667), idiom: .phone))
    var state = StepBackState(rail: session.buildRail, inspectorExpanded: true)
    CityRootView.stepBack(session: session, state: &state)
    #expect(session.selectedTile == nil)
}
#endif
