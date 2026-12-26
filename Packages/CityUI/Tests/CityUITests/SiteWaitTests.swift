import CoreGraphics
import Foundation
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// What a waiting building site's card and the placement bar say. Spec: `platform-shells` / A
// building site says what it waits for, A waiting site's card says what helps, The placement bar
// says that a site will wait.

/// A building that waits for its materials, having `delivered` of them.
@discardableResult
private func waitingSite(
    _ kind: BuildingKind, at anchor: TileCoordinate, delivered: [Good: Int] = [:], in world: inout World
) -> EntityID {
    let id = placeOperational(kind, at: anchor, in: &world)
    world.buildings[id]?.state = .constructing
    world.buildings[id]?.constructionState = .waitingForMaterials
    world.buildings[id]?.materialsDelivered = delivered
    return id
}

@MainActor
private func selecting(_ id: EntityID, in world: World) -> GameSession {
    let session = GameSession(world: world)
    session.selectedTile = world.buildings[id]?.anchor
    return session
}

private let first = TileCoordinate(x: 3, y: 4)
private let second = TileCoordinate(x: 6, y: 4)
/// Away from the strip's road along y = 3.
private let offRoad = TileCoordinate(x: 20, y: 6)

/// The ways a maker's work stops until the player changes something.
enum Stoppage: CaseIterable, Sendable {
    case noRoad, noRouteToStorage, noTreesInReach

    var issue: BuildingIssue {
        switch self {
        case .noRoad: .noRoad
        case .noRouteToStorage: .noRouteToStorage
        case .noTreesInReach: .noTreesInReach
        }
    }

    var maker: BuildingKind {
        self == .noTreesInReach ? .lumberjackHut : .sawmill
    }

    /// The site that waits and the maker of what it misses.
    fileprivate func build(in world: inout World) -> (EntityID, EntityID) {
        switch self {
        case .noRoad:
            let maker = placeOperational(.sawmill, at: offRoad, in: &world)
            return (waitingSite(.house, at: first, in: &world), maker)
        case .noRouteToStorage:
            let maker = placeOperational(.sawmill, at: offRoad, in: &world)
            let road = TileCoordinate(x: offRoad.x, y: offRoad.y - 1)
            placeOperational(.road, at: road, in: &world)
            world.roadGraph.addRoad(at: road)
            return (waitingSite(.house, at: first, in: &world), maker)
        case .noTreesInReach:
            // The strip is all grass; a physician with its planks waits for wood.
            let maker = placeOperational(.lumberjackHut, at: second, in: &world)
            return (waitingSite(.physician, at: first, delivered: [.planks: 3], in: &world), maker)
        }
    }
}

@MainActor
struct SiteWaitCardTests {
    @Test("scenario: A house without planks")
    func house() {
        var (world, _) = marketStrip()
        let site = waitingSite(.house, at: first, in: &world)
        #expect(selecting(site, in: world).inspector.siteWait?.lines.map(\.text) == ["Waiting for planks: 0 of 4"])
    }

    @Test("scenario: Two goods are missing")
    func twoGoods() {
        var (world, _) = marketStrip()
        let site = waitingSite(.physician, at: first, delivered: [.wood: 1], in: &world)
        #expect(selecting(site, in: world).inspector.siteWait?.lines.map(\.text) == [
            "Waiting for wood: 1 of 2", "Waiting for planks: 0 of 3"
        ])
    }

    @Test("scenario: A site under way has no such line")
    func underWay() {
        var (world, _) = marketStrip()
        let site = waitingSite(.house, at: first, delivered: [.planks: 4], in: &world)
        world.buildings[site]?.constructionState = .actively
        #expect(selecting(site, in: world).inspector.siteWait == nil)
    }

    @Test("a rival's site says nothing")
    func rivalSite() {
        var (world, _) = marketStrip()
        let site = waitingSite(.house, at: first, in: &world)
        world.buildings[site]?.owner = .rival(RivalID(1))
        #expect(selecting(site, in: world).inspector.siteWait == nil)
    }

    @Test("scenario: Nobody makes planks")
    func nobodyMakesPlanks() throws {
        var (world, hub) = marketStrip()
        let site = waitingSite(.house, at: first, in: &world)
        let session = selecting(site, in: world)
        let wait = try #require(session.inspector.siteWait)
        #expect(wait.help == "Not made on this island. Buy some at the market, or build: Sawmill.")
        #expect(wait.market == hub)

        session.openMarket(at: hub, first: .planks)

        #expect(session.marketVisit?.openGood == .planks)
        #expect(session.marketVisit?.goods.first == .planks)
        #expect(session.townMarket?.row(.planks)?.canBuy == true)
        #expect(session.selectedTile == first)
        session.trade(.bought, .planks, 4)
        #expect(session.world.pendingCommands.contains(.marketBuy(hub, .planks, 4)))
    }

    @Test("scenario: A sawmill stands on the island")
    func sawmill() {
        var (world, _) = marketStrip()
        placeOperational(.sawmill, at: second, in: &world)
        let site = waitingSite(.house, at: first, in: &world)
        let wait = selecting(site, in: world).inspector.siteWait
        #expect(wait?.help == "Made on this island. The next delivery comes here first.")
        #expect(wait?.market == nil)
    }

    @Test("scenario: An older site waits for the same good")
    func olderSite() {
        var (world, _) = marketStrip()
        placeOperational(.sawmill, at: TileCoordinate(x: 12, y: 4), in: &world)
        let older = waitingSite(.house, at: first, in: &world)
        let younger = waitingSite(.house, at: second, in: &world)
        #expect(selecting(younger, in: world).inspector.siteWait?.help
            == "Made on this island. An older building site is served first.")
        #expect(selecting(older, in: world).inspector.siteWait?.help
            == "Made on this island. The next delivery comes here first.")
    }

    @Test("an older site whose planks are on the way is no longer ahead")
    func olderSiteServed() {
        var (world, _) = marketStrip()
        placeOperational(.sawmill, at: TileCoordinate(x: 12, y: 4), in: &world)
        let older = waitingSite(.house, at: first, in: &world)
        let younger = waitingSite(.house, at: second, in: &world)
        let id = EntityID(raw: world.nextEntityRaw)
        world.carriers[id] = Carrier(
            id: id, path: [first],
            mission: .deliverToConstructionSite(good: .planks, amount: 4, fromProducer: older, toBuilding: older)
        )
        #expect(selecting(younger, in: world).inspector.siteWait?.help
            == "Made on this island. The next delivery comes here first.")
    }

    @Test("scenario: No market sells the good")
    func colony() {
        var (world, hub) = marketStrip()
        world.buildings[hub]?.state = .constructing
        let site = waitingSite(.house, at: first, in: &world)
        let wait = selecting(site, in: world).inspector.siteWait
        #expect(wait?.help == "Not made on this island. Build: Sawmill.")
        #expect(wait?.market == nil)
    }

    @Test("a good the market doesn't sell is not to be bought there")
    func iron() {
        var (world, _) = marketStrip()
        if let tech = Tech.unlocking(.smelter) {
            world.research.markResearched(tech)
        }
        let site = waitingSite(.steamEngine, at: first, delivered: [.wood: 2, .planks: 4], in: &world)
        let wait = selecting(site, in: world).inspector.siteWait
        #expect(wait?.help == "Not made on this island. Build: Smelter.")
        #expect(wait?.market == nil)
    }

    @Test("scenario: The only maker has stopped", arguments: Stoppage.allCases)
    func makerStopped(stoppage: Stoppage) throws {
        var (world, hub) = marketStrip()
        let (site, maker) = stoppage.build(in: &world)
        let session = selecting(site, in: world)
        #expect(session.snapshot.buildingIssues[maker] == stoppage.issue)
        let wait = try #require(session.inspector.siteWait)
        #expect(wait.help == "Made on this island, but the work has stopped. Check: \(stoppage.maker.displayName).")
        #expect(wait.market == hub)
    }

    @Test("one sawmill at work keeps the next delivery, though another has stopped")
    func oneStoppedOneWorking() {
        var (world, _) = marketStrip()
        placeOperational(.sawmill, at: offRoad, in: &world)
        let working = placeOperational(.sawmill, at: second, in: &world)
        let site = waitingSite(.house, at: first, in: &world)
        let session = selecting(site, in: world)
        // Missing wood doesn't stop it: the text would flicker.
        #expect(session.snapshot.buildingIssues[working] == .missingInputs([.wood]))
        #expect(session.inspector.siteWait?.help == "Made on this island. The next delivery comes here first.")
        #expect(session.inspector.siteWait?.market == nil)
    }

    @Test("a stopped sawmill comes before an older site")
    func stoppedBeforeOlder() {
        var (world, _) = marketStrip()
        placeOperational(.sawmill, at: offRoad, in: &world)
        waitingSite(.house, at: first, in: &world)
        let younger = waitingSite(.house, at: second, in: &world)
        #expect(selecting(younger, in: world).inspector.siteWait?.help
            == "Made on this island, but the work has stopped. Check: Sawmill.")
    }

    @Test("a stopped maker of a good no market sells names it without a button")
    func stoppedWithoutMarket() {
        var (world, hub) = marketStrip()
        world.buildings[hub]?.state = .constructing
        placeOperational(.sawmill, at: offRoad, in: &world)
        let site = waitingSite(.house, at: first, in: &world)
        let wait = selecting(site, in: world).inspector.siteWait
        #expect(wait?.help == "Made on this island, but the work has stopped. Check: Sawmill.")
        #expect(wait?.market == nil)
    }

    @Test("the German sentences name the good in full")
    func german() {
        Language.$scoped.withValue(.de) {
            #expect(GameText.string("site.madeHere")
                == "Das wird auf dieser Insel hergestellt. Die nächste Lieferung kommt zuerst hierher.")
            #expect(GameText.string("site.olderFirst")
                == "Das wird auf dieser Insel hergestellt. Eine ältere Baustelle ist zuerst dran.")
            #expect(GameText.string("site.makerStopped", "X")
                == "Das wird auf dieser Insel hergestellt, aber die Arbeit steht still. Sieh nach: X.")
            #expect(GameText.string("site.notMadeHere", "X")
                == "Das wird auf dieser Insel nicht hergestellt. Kauf die Ware am Markt oder baue: X.")
            #expect(GameText.string("site.notMadeHere.noMarket", "X")
                == "Das wird auf dieser Insel nicht hergestellt. Baue: X.")
        }
    }

    @Test("every site's card breaks no word at the narrowest card's width", arguments: Language.shipped)
    func nothingIsCutOff(language: Language) throws {
        try Language.$scoped.withValue(language) {
            let width = InspectorCalloutLayout.width(for: .mac) - 2 * InspectorCalloutLayout.padding.width
            @MainActor func size(_ view: some View, width: CGFloat?) throws -> CGSize {
                let renderer = ImageRenderer(content: view)
                renderer.proposedSize = ProposedViewSize(width: width, height: nil)
                return try #require(renderer.cgImage.map { CGSize(width: $0.width, height: $0.height) })
            }
            @MainActor func check(_ wait: SiteWait, _ name: String) throws {
                for word in wait.texts.flatMap({ $0.split(separator: " ") }) {
                    let fits = try size(Text(verbatim: String(word)).font(.caption.weight(.semibold)), width: nil).width
                    #expect(fits <= width - SiteWaitView.lineInset, "\(name): \(word)")
                }
                #expect(try size(SiteWaitView(wait: wait) { _, _ in }, width: width).width <= width, "\(name)")
            }
            for spec in BuildingCatalog.all where !spec.materialCost.isEmpty {
                var (world, _) = marketStrip()
                let site = waitingSite(spec.kind, at: first, in: &world)
                try check(#require(selecting(site, in: world).inspector.siteWait), "\(spec.kind)")
            }
            // The stopped sentence with every material's maker.
            let materials = Set(BuildingCatalog.all.flatMap(\.materialCost.keys))
            for maker in BuildingCatalog.all {
                let outputs = ProductionCatalog.recipe(for: maker.kind)?.outputs ?? [:]
                guard let good = outputs.keys.first(where: materials.contains) else { continue }
                var (world, _) = marketStrip()
                let buyer = try #require(BuildingCatalog.all.first { $0.materialCost[good] != nil })
                placeOperational(maker.kind, at: offRoad, in: &world)
                let delivered = buyer.materialCost.filter { $0.key != good }
                let site = waitingSite(buyer.kind, at: first, delivered: delivered, in: &world)
                let wait = try #require(selecting(site, in: world).inspector.siteWait)
                #expect(wait.help?.contains(maker.kind.displayName) == true, "\(maker.kind)")
                try check(wait, "stopped \(maker.kind)")
            }
        }
    }
}

/// How the town center can stop trading while its market is open.
enum CenterLoss: CaseIterable, Sendable {
    case burns, demolished
}

/// The market opened from a site's card: the selection stays on the site, not the town center.
@MainActor
struct SiteWaitMarketTests {
    private func openFromSite() throws -> (GameSession, EntityID) {
        var (world, hub) = marketStrip()
        world.testMaterialCredits = [:]
        world.economy.balance = 1000
        waitingSite(.house, at: first, in: &world)
        let session = GameSession(world: world)
        session.adopt(HUDLayout.make(size: CGSize(width: 375, height: 667), idiom: .phone))
        session.selectedTile = first
        session.openMarket(at: hub, first: .planks)
        try #require(session.showsMarketSheet)
        return (session, hub)
    }

    @Test("buying and closing leaves the site's card")
    func buyAndClose() throws {
        let (session, _) = try openFromSite()
        session.trade(.bought, .planks, 4)
        session.step()
        #expect(session.showsMarketSheet, "a trade leaves the market open")
        session.closeMarket()
        #expect(session.cardTile == first)
        #expect(session.inspector.title == BuildingKind.house.displayName)
        #expect(session.inspector.siteWait == nil, "the planks reached the site")
    }

    @Test("a town center that stops trading shuts the market and leaves the site's card", arguments: CenterLoss.allCases)
    func centerLost(loss: CenterLoss) throws {
        let (session, hub) = try openFromSite()
        switch loss {
        case .burns: session.world.buildings[hub]?.state = .burning
        case .demolished: session.enqueue(.demolish(at: TileCoordinate(x: 0, y: 0)))
        }
        session.step()
        #expect((session.world.buildings[hub] == nil) == (loss == .demolished))
        #expect(session.marketVisit == nil)
        #expect(session.cardTile == first)
        let wait = try #require(session.inspector.siteWait)
        #expect(wait.market == nil)
        #expect(wait.help == "Not made on this island. Build: Sawmill.")
    }
}

@MainActor
struct SiteWaitBarTests {
    private func pending(_ world: World) -> PlacementBarContent? {
        var world = world
        // The fixture's hidden store would pay for anything.
        world.testMaterialCredits = [:]
        let session = GameSession(world: world)
        session.pendingPlacement = PendingPlacement(kind: .house, anchor: first, origin: first)
        return session.placementBar
    }

    @Test("scenario: A house without planks can start")
    func canStart() {
        var (world, _) = marketStrip()
        world.economy.balance = 1000
        placeOperational(.sawmill, at: second, in: &world)
        let bar = pending(world)
        #expect(bar?.reason == nil)
        #expect(bar?.waitLine == "You can start. It waits for 4 planks")
        #expect(bar?.materials.map(\.text) == ["0 of 4"])
        #expect(bar?.materials.map(\.isWaited) == [true])
        #expect(bar?.spokenSummary.contains("You can start. It waits for 4 planks") == true)
    }

    @Test("scenario: A refused house stays red")
    func refused() {
        var (world, _) = marketStrip()
        world.economy.balance = 1000
        let bar = pending(world)
        #expect(bar?.reason != nil)
        #expect(bar?.waitLine == nil)
        #expect(bar?.materials.map(\.isShort) == [true])
        #expect(bar?.materials.map(\.isWaited) == [false])
    }

    @Test("a house the player can't pay for stays red though a sawmill stands")
    func noMoney() {
        var (world, _) = marketStrip()
        world.economy.balance = 0
        placeOperational(.sawmill, at: second, in: &world)
        let bar = pending(world)
        #expect(bar?.waitLine == nil)
        #expect(bar?.materials.map(\.isWaited) == [false])
    }

    @Test("the armed tool's chip says the same line as the bar, when the building would start")
    func toolStrip() {
        let cost = GhostCost(need: 4, have: 0, status: .queueable)
        #expect(ToolStripView.label(for: .planks, cost: cost, canStart: true)
            == "Planks: 0 in store, 4 needed. You can start. It waits for 4 planks")
        #expect(ToolStripView.label(for: .planks, cost: cost) == "Planks: 0 in store, 4 needed. It waits for the rest")
    }

    @Test("the waiting line only adds to the bar's height, and never beside a reason")
    func buttonsStay() throws {
        var (world, _) = marketStrip()
        world.economy.balance = 1000
        placeOperational(.sawmill, at: second, in: &world)
        let bar = try #require(pending(world))
        let renderer = ImageRenderer(
            content: PlacementBarView(content: bar, confirm: {}, cancel: {}, chooseAnother: {})
                .frame(width: 359)
        )
        let height = try #require(renderer.cgImage).height
        #expect(CGFloat(height) >= PlacementBarLayout.rowHeight + PlacementBarLayout.reasonHeight)
    }
}
