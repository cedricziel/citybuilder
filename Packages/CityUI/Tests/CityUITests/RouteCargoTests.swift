import Foundation
import Testing
@testable import CityCore
@testable import CityUI

// The planner's port rows, its message and what Commit refuses. Spec:
// `platform-shells` / A row for each port of the route, A row says what the
// ship does there, The route planner says what comes next, Commit needs
// ports, a way and goods.

private let load: [ManifestAction] = [.loadUpTo(good: .planks, qty: 20)]

private extension RouteFixture {
    /// The planner with a stop at the player's port and one at the rival's.
    func plan() throws -> RouteAuthoringViewModel {
        session.beginRouteAuthoring(from: playerPort)
        session.handleTap(at: TileCoordinate(x: 12, y: 4))
        return try #require(authoring)
    }
}

// MARK: - Message and Commit

@MainActor
@Test("scenario: two ports ask for goods")
func scenarioTwoPortsAskForGoods() throws {
    let planner = try RouteFixture().plan()
    #expect(planner.message == "What should the ship carry? Tap Goods.")
    #expect(!planner.isWarning)
}

@MainActor
@Test("scenario: goods make the route ready")
func scenarioGoodsMakeTheRouteReady() throws {
    let fixture = try RouteFixture()
    let planner = try fixture.plan()
    planner.setManifest(load, forPort: fixture.playerPort)
    planner.setManifest([.unloadUpTo(good: .planks, qty: 20)], forPort: fixture.rivalPort)
    #expect(planner.message == "Ready. Tap ports and water to add more stops.")
    #expect(!planner.isWarning)
}

@MainActor
@Test("scenario: a good that only goes one way is pointed out, not refused")
func scenarioAGoodThatOnlyGoesOneWayIsPointedOut() throws {
    let fixture = try RouteFixture()
    let planner = try fixture.plan()
    planner.setManifest(load, forPort: fixture.playerPort)
    #expect(planner.message == "No port unloads planks.")
    #expect(!planner.isWarning)
    Language.$scoped.withValue(.de) {
        #expect(planner.message == "Kein Hafen entlädt Bretter.")
    }

    planner.setManifest([], forPort: fixture.playerPort)
    planner.setManifest([.unloadUpTo(good: .planks, qty: 20)], forPort: fixture.rivalPort)
    #expect(planner.message == "No port loads planks.")
    Language.$scoped.withValue(.de) {
        #expect(planner.message == "Kein Hafen lädt Bretter.")
    }

    fixture.session.commitRouteAuthoring()
    #expect(fixture.session.routeAuthoring == nil)
}

@MainActor
@Test("scenario: a red leg is not ready")
func scenarioARedLegIsNotReady() throws {
    let fixture = try RouteFixture()
    fixture.session.beginRouteAuthoring(from: fixture.playerPort)
    // Around the lone grass tile at (8, 2), straight over it.
    for tile in [TileCoordinate(x: 8, y: 3), TileCoordinate(x: 8, y: 1), TileCoordinate(x: 12, y: 4)] {
        fixture.session.handleTap(at: tile)
    }
    let planner = try #require(fixture.authoring)
    planner.setManifest(load, forPort: fixture.playerPort)
    #expect(planner.message == "A red leg crosses land. Add water stops around it.")
    #expect(!planner.isWarning)
}

@MainActor
@Test("scenario: commit without goods is refused")
func scenarioCommitWithoutGoodsIsRefused() throws {
    let fixture = try RouteFixture()
    let planner = try fixture.plan()
    fixture.session.commitRouteAuthoring()
    #expect(fixture.session.world.pendingCommands.isEmpty)
    #expect(fixture.authoring === planner)
    #expect(planner.commitRejectionReason == .noGoods)
    #expect(planner.message == "No goods yet: the ship would sail empty.")
    #expect(planner.isWarning)
}

/// The panel brings the message into view on each refusal, also for the reason it already shows.
@MainActor
@Test("A second refusal counts again")
func aSecondRefusalCountsAgain() throws {
    let fixture = try RouteFixture()
    let planner = try fixture.plan()
    fixture.session.commitRouteAuthoring()
    fixture.session.commitRouteAuthoring()
    #expect(planner.refusals == 2)
}

@MainActor
@Test("scenario: saved goods clear the refusal")
func scenarioSavedGoodsClearTheRefusal() throws {
    let fixture = try RouteFixture()
    let planner = try fixture.plan()
    fixture.session.commitRouteAuthoring()
    planner.setManifest(load, forPort: fixture.playerPort)
    #expect(!planner.isWarning)
    fixture.session.commitRouteAuthoring()
    #expect(fixture.session.routeAuthoring == nil)
    #expect(fixture.session.world.pendingCommands.count == 1)
}

@MainActor
@Test("A route that only unloads is accepted")
func aRouteThatOnlyUnloadsIsAccepted() throws {
    let fixture = try RouteFixture()
    let planner = try fixture.plan()
    planner.setManifest([.unloadUpTo(good: .planks, qty: 20)], forPort: fixture.rivalPort)
    fixture.session.commitRouteAuthoring()
    #expect(fixture.session.routeAuthoring == nil)
}

// MARK: - Port rows

@MainActor
@Test("scenario: ports are rows and water stops are not")
func scenarioPortsAreRowsAndWaterStopsAreNot() throws {
    let fixture = try RouteFixture()
    fixture.session.beginRouteAuthoring(from: fixture.rivalPort)
    for tile in [RouteFixture.water, TileCoordinate(x: 6, y: 8), TileCoordinate(x: 3, y: 4)] {
        fixture.session.handleTap(at: tile)
    }
    let planner = try #require(fixture.authoring)
    let island = try #require(planner.ports.first { $0.isYours }).name
    #expect(!island.isEmpty)
    #expect(planner.inProgressWaypoints.count == 4)
    #expect(planner.stopRows.map { "\($0.number) \($0.name)" } == [
        "1 \(fixture.rivalName)'s port", "2 Your port on \(island)"
    ])
}

@MainActor
@Test("scenario: goods opens that port's editor")
func scenarioGoodsOpensThatPortsEditor() throws {
    let fixture = try RouteFixture()
    let planner = try fixture.plan()
    #expect(planner.stopRows.map(\.port) == [fixture.playerPort, fixture.rivalPort])
}

@MainActor
@Test("scenario: a row names the goods and the price")
func scenarioARowNamesTheGoodsAndThePrice() throws {
    let fixture = try RouteFixture()
    let planner = try fixture.plan()
    #expect(planner.stopRows.map(\.goods) == [[], []])
    planner.setManifest(load, forPort: fixture.rivalPort)
    #expect(planner.stopRows.last?.goods == ["Buy 20 planks · $10 each"])
    Language.$scoped.withValue(.de) {
        #expect(planner.stopRows.last?.goods == ["20 Bretter kaufen · je $10"])
    }
}

@MainActor
@Test("A row counts one of a good in the singular")
func aRowCountsOneInTheSingular() {
    func home(_ action: ManifestAction) -> String {
        ManifestEditorModel.shortLine(for: action, atRival: false)
    }
    let unload = ManifestAction.unloadUpTo(good: .planks, qty: 1)
    let sell = ManifestAction.unloadUpTo(good: .tools, qty: 1)
    #expect(home(unload) == "Unload 1 plank")
    #expect(ManifestEditorModel.shortLine(for: sell, atRival: true) == "Sell 1 tool · $22 each")
    Language.$scoped.withValue(.de) {
        #expect(home(unload) == "1 Brett entladen")
        #expect(ManifestEditorModel.shortLine(for: sell, atRival: true) == "1 Werkzeug verkaufen · je $22")
        #expect(home(.loadUpTo(good: .planks, qty: 20)) == "20 Bretter laden")
    }
}

@MainActor
@Test("scenario: many actions are counted")
func scenarioManyActionsAreCounted() throws {
    let fixture = try RouteFixture()
    let planner = try fixture.plan()
    let two: [ManifestAction] = load + [.unloadUpTo(good: .wood, qty: 5)]
    planner.setManifest(two, forPort: fixture.playerPort)
    #expect(planner.stopRows.first?.goods == ["Load 20 planks", "Unload 5 wood"])
    planner.setManifest(two + [.loadUpTo(good: .food, qty: 10)], forPort: fixture.playerPort)
    #expect(planner.stopRows.first?.goods == ["Load 20 planks", "and 2 more"])
    Language.$scoped.withValue(.de) {
        #expect(planner.stopRows.first?.goods == ["20 Bretter laden", "und 2 weitere"])
    }
}

@MainActor
@Test("A port stopped at twice shows the same goods in both rows")
func aPortStoppedAtTwiceShowsTheSameGoods() throws {
    let fixture = try RouteFixture()
    let planner = try fixture.plan()
    fixture.session.handleTap(at: TileCoordinate(x: 3, y: 4))
    planner.setManifest(load, forPort: fixture.playerPort)
    #expect(planner.stopRows.map(\.goods) == [["Load 20 planks"], [], ["Load 20 planks"]])
}
