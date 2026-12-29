import Testing
@testable import CityCore
@testable import CityUI

extension SettlingGame {
    /// First steps are over, so the next goal holds the card's place.
    func knowsTheBasics() {
        session.isFirstStepsDone = true
        session.refreshFirstSteps()
        session.refreshNextGoal()
    }

    var line: SettlementLine? {
        session.guideCard?.foot
    }
}

@MainActor
private func basics(money: Int64 = 11640) throws -> SettlingGame {
    let game = try SettlingGame(money: money)
    game.knowsTheBasics()
    return game
}

@MainActor
@Test("scenario: saving")
func scenarioSaving() throws {
    let game = try basics(money: 5640)
    let line = try #require(game.line)
    #expect(line.title == "Save for \(game.name)")
    #expect(line.detail == "$5,640 of $11,000 · wood grows back")
    #expect(try Int((#require(line.fill) * 100).rounded()) == 51)
    #expect(!line.isReady)
    #expect(game.session.guideCard?.title == "Next goal: Merchants")
}

@MainActor
@Test("scenario: ready")
func scenarioReady() throws {
    let game = try basics()
    let line = try #require(game.line)
    #expect(line.title == "Settle \(game.name) now")
    #expect(line.detail == "Old forest: wood that grows back")
    #expect(line.fill == nil)
    #expect(line.isReady)
}

@MainActor
@Test("scenario: one place, one card")
func scenarioOnePlaceOneCard() throws {
    let game = try basics(money: 5640)
    game.session.showSailingSteps()
    #expect(game.session.guideCard?.foot == nil)

    game.session.hideSailingCard()
    #expect(game.line != nil)
}

@MainActor
@Test("First steps hold the place without a line, and a hidden card has none")
func firstStepsAndTheHiddenCardHaveNoLine() throws {
    let game = try SettlingGame()
    #expect(game.session.guideCard != nil)
    #expect(game.line == nil)

    game.knowsTheBasics()
    game.session.isFirstStepsHidden = true
    #expect(game.session.guideCard == nil)
}

@MainActor
@Test("scenario: the last age")
func scenarioTheLastAge() throws {
    var world = try SettlingGame().session.world
    world.age = try #require(Age.allCases.last)
    let session = GameSession(world: world)
    session.isFirstStepsDone = true
    session.refreshFirstSteps()
    session.refreshNextGoal()

    #expect(session.nextGoalGuide == nil)
    let card = try #require(session.guideCard)
    let line = try #require(card.foot)
    #expect(card.title == line.title)
    #expect(card.rows(idiom: .phone).isEmpty)
    #expect(card.collapsedText == line.title)
}

@MainActor
@Test("a game without islands to settle has no line")
func aGameWithoutIslandsToSettleHasNoLine() {
    let session = GameSession(world: World.newGame(layout: .archipelago, seed: 0, islandGame: true))
    session.isFirstStepsDone = true
    session.refreshFirstSteps()
    session.refreshNextGoal()
    #expect(session.guideCard != nil)
    #expect(session.guideCard?.foot == nil)
}

@MainActor
@Test("a tap on the line shows the island and its offer")
func aTapOnTheLineShowsTheOffer() throws {
    let game = try basics(money: 5640)
    try game.session.follow(#require(game.line).tap, animated: false)
    #expect(game.card?.island == game.first)
    let site = try #require(game.session.world.settlementSite(on: game.first))
    #expect(game.session.world.camera.centerX == Double(site.x))
}

@MainActor
@Test("under way the line names the landing, and a tap follows the ship")
func underWayTheLineNamesTheLanding() throws {
    let game = try basics()
    try game.tap(game.first)
    game.session.sendSettlers()
    game.session.step()

    let line = try #require(game.line)
    #expect(line.title == "Settlers on their way")
    let seconds = try #require(game.voyage?.seconds)
    #expect(line.detail == "They land on \(game.name) in about \(seconds) seconds")
    #expect(!line.isReady)

    game.session.follow(line.tap, animated: false)
    #expect(game.session.selectedTile == nil)
    #expect(game.session.shipFollow?.ship == game.session.world.settlerVoyage?.shipID)
}

@MainActor
@Test("the line in German")
func theLineInGerman() throws {
    let game = try basics(money: 5640)
    try Language.$scoped.withValue(.de) {
        let line = try #require(game.line)
        #expect(line.title == "Spare für \(game.name)")
        #expect(line.detail == "$5.640 von $11.000 · Holz wächst nach")
    }
}

// MARK: - Ships & islands

@MainActor
private func list(_ game: SettlingGame) -> ShipsList {
    ShipsList.make(world: game.session.world, routes: [])
}

@MainActor
@Test("scenario: the price in the list")
func scenarioThePriceInTheList() throws {
    let game = try SettlingGame(money: 5640)
    let settling = try #require(list(game).settling)
    #expect(settling.island == game.first)
    #expect(settling.name == game.name)
    #expect(settling.detail == "Nobody lives here · old forest")
    #expect(settling.price == "$10,000")
    #expect(settling.readyTitle == nil)
    // Listed after the player's islands, before the rivals'.
    let rivals = list(game).islands.drop { $0.rivalColour == nil }
    #expect(!rivals.isEmpty)
    #expect(list(game).ownIslands + rivals == list(game).islands)
}

@MainActor
@Test("while the town can pay, a row at the top says so")
func aRowAtTheTopSaysSo() throws {
    let game = try SettlingGame()
    #expect(list(game).settling?.readyTitle == "You can settle \(game.name)")
}

@MainActor
@Test("a row of the island shows its offer")
func aRowOfTheIslandShowsItsOffer() throws {
    let game = try SettlingGame()
    game.session.isRoutesPresented = true
    game.session.showOffer(of: game.first, animated: false)
    #expect(!game.session.isRoutesPresented)
    #expect(game.card?.island == game.first)
}

@MainActor
@Test("scenario: from the list")
func scenarioFromTheList() throws {
    let game = try SettlingGame()
    try game.tap(game.first)
    game.session.sendSettlers()
    game.session.step()
    game.session.dismissSettlementCard()

    #expect(list(game).settling == nil)
    let ship = try #require(list(game).ships.last)
    #expect(ship.id == game.session.world.settlerVoyage?.shipID)
    #expect(ship.title == "Ship \(list(game).ships.count)", "the number it keeps once it has landed")
    #expect(ship.detail == "Settlers sail to \(game.name)")
    #expect(ship.recall?.isSending == false)

    game.session.recallSettlers()
    game.session.recallSettlers()
    #expect(game.orders(.recallSettlers) == 1)
    #expect(list(game).ships.last?.recall?.isSending == true)
}

@MainActor
@Test("scenario: old games")
func scenarioOldGames() {
    let world = World.newGame(layout: .archipelago, seed: 0, islandGame: true)
    #expect(ShipsList.make(world: world, routes: []).settling == nil)
}

// MARK: - No way there

@MainActor
@Test("no line for an island no ship can reach, so the folded card stays as it was")
func noLineForAnIslandNoShipCanReach() throws {
    let game = try SettlingGame(reachable: false)
    game.knowsTheBasics()
    #expect(game.session.guideCard != nil)
    #expect(game.line == nil)
}

@MainActor
@Test("an island no ship can reach is listed without a price, and no row asks to settle it")
func anIslandNoShipCanReachHasNoPrice() throws {
    let game = try SettlingGame(reachable: false)
    let settling = try #require(list(game).settling)
    #expect(settling.name == game.name)
    #expect(settling.price == nil)
    #expect(settling.readyTitle == nil)
}

extension SettlingGame {
    /// Puts the settlers' ship on a route that loads wood at `port`.
    func takeWood(from port: EntityID) throws {
        let id = EntityID(raw: session.world.nextEntityRaw)
        session.world.nextEntityRaw &+= 1
        session.world.routes[id] = Route(
            id: id, waypoints: [.port(id: port)], manifest: [port: [.loadUpTo(good: .wood, qty: 40)]],
            speed: ShipClass.default.baseSpeed, state: .active
        )
        let ship = try #require(session.world.ships.values.filter { $0.owner == .player }.map(\.id).max { $0.raw < $1.raw })
        session.world.ships[ship]?.routeID = id
    }
}

@MainActor
@Test("scenario: after the landing")
func scenarioAfterTheLanding() throws {
    let game = try SettlingGame(money: 100_000)
    game.knowsTheBasics()
    game.land()
    game.buildTownCenter()

    let noPort = try #require(game.line)
    #expect(noPort.title == "\(game.name): build a port")
    #expect(noPort.detail == "Then ships can bring the wood home")
    #expect(noPort.fill == nil)
    #expect(!noPort.isReady)
    let site = try #require(game.session.world.harbour(on: game.first))
    game.session.follow(noPort.tap, animated: false)
    #expect(game.session.buildRail.openDrawer == BuildCategory.of(.port))
    #expect(game.cameraPoint == [Double(site.x), Double(site.y)])

    let port = try game.buildPort()
    game.session.refreshNextGoal()
    let noRoute = try #require(game.line)
    #expect(noRoute.title == "Bring the wood home")
    #expect(noRoute.detail == "Tap the port on \(game.name)")
    game.session.follow(noRoute.tap, animated: false)
    #expect(game.session.selectedTile == game.session.world.buildings[port]?.anchor)

    try game.takeWood(from: port)
    game.session.world.economy.balance = 5000
    game.session.refreshNextGoal()
    let next = try #require(game.line)
    #expect(next.title == "Save for \(game.session.islandName(game.later))")
    #expect(next.detail == "$5,000 of $16,000 · wood grows back")
}
