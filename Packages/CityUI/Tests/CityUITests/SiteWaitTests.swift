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
        #expect(wait.help == "Not made on this island. Buy it at the market, or build: Sawmill.")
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

    @Test("every site's card breaks no word at the narrowest card's width", arguments: Language.shipped)
    func nothingIsCutOff(language: Language) throws {
        try Language.$scoped.withValue(language) {
            let width = InspectorCalloutLayout.width(for: .mac) - 2 * InspectorCalloutLayout.padding.width
            @MainActor func size(_ view: some View, width: CGFloat?) throws -> CGSize {
                let renderer = ImageRenderer(content: view)
                renderer.proposedSize = ProposedViewSize(width: width, height: nil)
                return try #require(renderer.cgImage.map { CGSize(width: $0.width, height: $0.height) })
            }
            for spec in BuildingCatalog.all where !spec.materialCost.isEmpty {
                var (world, _) = marketStrip()
                let site = waitingSite(spec.kind, at: first, in: &world)
                let wait = try #require(selecting(site, in: world).inspector.siteWait)
                for word in wait.texts.flatMap({ $0.split(separator: " ") }) {
                    let fits = try size(Text(verbatim: String(word)).font(.caption.weight(.semibold)), width: nil).width
                    #expect(fits <= width - SiteWaitView.lineInset, "\(spec.kind): \(word)")
                }
                #expect(try size(SiteWaitView(wait: wait) { _, _ in }, width: width).width <= width, "\(spec.kind)")
            }
        }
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
