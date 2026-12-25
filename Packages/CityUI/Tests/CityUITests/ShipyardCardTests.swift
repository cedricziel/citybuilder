#if canImport(AppKit)
import AppKit
#endif
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// Spec: openspec/changes/build-ships-to-order, `platform-shells` / The shipyard's card takes orders.

private let spot = TileCoordinate(x: 6, y: 4)

/// A selected shipyard of the player's beside a road to the town center.
@MainActor
private struct Yard {
    let session: GameSession
    let id: EntityID

    init(_ kind: BuildingKind = .shipyard, ordered: Bool = false, stock: [Good: Int] = [:]) {
        var (world, _) = marketStrip()
        let id = placeOperational(kind, at: spot, in: &world)
        world.buildings[id]?.awaitsShipOrder = !ordered
        for (good, amount) in stock {
            _ = world.stockpiles[id]?.deposit(good, amount: amount)
        }
        world.economy.balance = 10000
        session = GameSession(world: world)
        session.selectedTile = spot
        self.id = id
    }

    var card: ShipyardCard? {
        session.inspector.shipyard
    }
}

private let order = ShipyardCard(
    line: "No ship on order", title: "Order a ship", subtitle: "20 wood, 10 planks", orders: true, isEnabled: true
)

private func cancel(_ line: String) -> ShipyardCard {
    ShipyardCard(line: line, title: "Cancel the order", subtitle: nil, orders: false, isEnabled: true)
}

@MainActor
struct ShipyardCardTests {
    @Test("scenario: the button names the cost")
    func buttonNamesTheCost() {
        let yard = Yard()
        #expect(yard.card == order)
        #expect(yard.card?.spoken == "Order a ship, 20 wood, 10 planks")
        #expect(yard.session.inspector.frontLines.contains("No ship on order"))
        #expect(yard.session.inspector.problem == nil)
    }

    @Test("scenario: a ship on its way")
    func shipOnItsWay() {
        let yard = Yard(ordered: true, stock: [.wood: 20, .planks: 10])
        var progress = ProductionProgress()
        progress.ticksThisCycle = 60
        yard.session.world.productions[yard.id] = progress
        #expect(yard.card == cancel("Ship ready in 0:14"))
        #expect(yard.card?.spoken == "Cancel the order")
        #expect(yard.session.inspector.frontLines.contains("Ship ready in 0:14"))
    }

    @Test("scenario: an order without wood waits")
    func orderWithoutWoodWaits() {
        let yard = Yard(ordered: true, stock: [.planks: 10])
        yard.session.step()
        #expect(yard.card == cancel("Ship on order"))
        #expect(yard.session.inspector.problem == "Waiting for wood")
    }

    @Test("scenario: an order while paused")
    func orderWhilePaused() {
        let yard = Yard()
        yard.session.isPaused = true
        let tick = yard.session.world.tickCount
        yard.session.orderShip(true)
        #expect(yard.card == cancel("Ship on order"))
        yard.session.orderShip(false)
        #expect(yard.card == order)
        yard.session.orderShip(true)
        #expect(yard.session.world.tickCount == tick)

        yard.session.isPaused = false
        yard.session.step()
        #expect(yard.session.world.buildings[yard.id]?.awaitsShipOrder == false)
        #expect(yard.card == cancel("Ship on order"))
    }

    @Test("scenario: no order after the end", arguments: [false, true])
    func noOrderAfterTheEnd(ordered: Bool) {
        let yard = Yard(ordered: ordered)
        yard.session.world.economy.gameOver = true
        #expect(yard.card?.title == "Order a ship")
        #expect(yard.card?.subtitle == "The game is over")
        #expect(yard.card?.isEnabled == false)
        #expect(yard.card?.line == (ordered ? "Ship on order" : "No ship on order"))
    }

    @Test("only a standing shipyard of the player's has the card")
    func onlyAStandingShipyard() {
        for state in [BuildingState.constructing, .burning] {
            let yard = Yard()
            yard.session.world.buildings[yard.id]?.state = state
            #expect(yard.card == nil, "\(state)")
        }
        let rivals = Yard()
        rivals.session.world.buildings[rivals.id]?.owner = .rival(1)
        #expect(rivals.card == nil)
        for kind in [BuildingKind.sawmill, .port, .ruins] {
            #expect(Yard(kind).card == nil, "\(kind)")
        }
    }

    @Test("the recipe names a ship")
    func recipeNamesAShip() throws {
        let recipe = try #require(RecipeSummary(kind: .shipyard))
        #expect(recipe.ships == 1)
        #expect(recipe.spokenLabel == "Makes 1 ship from 20 wood, 10 planks")
        #expect(try #require(RecipeSummary(kind: .sawmill)).ships == 0)
    }

    #if canImport(AppKit)
    @Test("the button is at least 44 points high", arguments: [order, cancel("Ship on order")])
    func buttonHeight(card: ShipyardCard) {
        #expect(NSHostingView(rootView: ShipyardButton(card: card) { _ in }).fittingSize.height >= 44)
    }
    #endif

    #if canImport(AppKit)
    @Test("the recipe wraps to a second row where one row can't hold it", arguments: [Language.en, .de])
    func recipeWraps(language: Language) throws {
        try Language.$scoped.withValue(language) {
            let recipe = try #require(RecipeSummary(kind: .shipyard))
            let height = { (width: CGFloat) in
                NSHostingView(rootView: RecipeRow(recipe: recipe).frame(width: width)).fittingSize.height
            }
            let oneRow = height(600)
            // The narrowest card's content.
            #expect(height(196) == oneRow)
            // Two rows of chips; an amount broken between its digits would make it taller still.
            #expect(height(120) > oneRow)
            #expect(height(120) <= 2 * oneRow + 6)
        }
    }
    #endif

    @Test("the card in German")
    func german() {
        Language.$scoped.withValue(.de) {
            let yard = Yard()
            #expect(yard.card?.line == "Kein Schiff bestellt")
            #expect(yard.card?.title == "Schiff bestellen")
            #expect(yard.card?.subtitle == "20 Holz, 10 Bretter")
            #expect(RecipeSummary(kind: .shipyard)?.spokenLabel == "Macht 1 Schiff aus 20 Holz, 10 Brettern")
            yard.session.orderShip(true)
            #expect(yard.card?.line == "Schiff bestellt")
            #expect(yard.card?.title == "Auftrag stornieren")
            let ready = Yard(ordered: true, stock: [.wood: 20, .planks: 10])
            #expect(ready.card?.line == "Schiff fertig in 0:20")
        }
    }
}
