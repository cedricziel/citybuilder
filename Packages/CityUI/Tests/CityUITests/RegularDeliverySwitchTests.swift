import Testing
@testable import CityCore
@testable import CityUI

// platform-shells / Switching the regular delivery, openspec/changes/add-regular-delivery (design D6).

/// The island game of seed 0 with $1,000 and the home town center selected.
@MainActor
private func deliverySession(
    age: Age = .medieval, last: DeliveryReport? = nil, islandGame: Bool = true
) throws -> GameSession {
    var world = World.newGame(layout: islandGame ? .archipelago : .singleIsland, seed: 0, age: age, islandGame: islandGame)
    world.economy.balance = 1000
    world.islandGame?.lastDelivery = last
    let center = try #require(
        world.regularDelivery?.townCenter ?? world.goodsBuffers(of: .player).first { $0.kind == .townCenter }?.id
    )
    let session = GameSession(world: world)
    session.selectedTile = world.buildings[center]?.anchor
    return session
}

@MainActor
private func delivery(in session: GameSession) throws -> TownMarketSection.Delivery {
    try #require(session.townMarket?.delivery)
}

private func report(_ bought: Int, of amount: Int = 7, _ shortfall: DeliveryReport.Shortfall? = nil) -> DeliveryReport {
    DeliveryReport(amount: amount, bought: bought, shortfall: shortfall)
}

@MainActor
@Test("scenario: the control names amount and price")
func scenarioTheControlNamesAmountAndPrice() throws {
    let offer = try delivery(in: deliverySession(age: .renaissance))
    #expect(offer.good == .beer)
    #expect(!offer.isOn)
    #expect(offer.isEnabled)
    #expect(offer.detail == "Up to 7 each season, $32 each")
    #expect(try delivery(in: deliverySession()).detail == "Up to 3 each season, $32 each")
}

@MainActor
@Test("scenario: a short delivery says why")
func scenarioAShortDeliverySaysWhy() throws {
    let short = try delivery(in: deliverySession(age: .renaissance, last: report(2, .treasury)))
    #expect(short.isOn)
    #expect(short.detail == "2 of 7 came: treasury stays above $500")
}

private struct Line: Sendable {
    let last: DeliveryReport
    let english: String
    let german: String

    init(_ last: DeliveryReport, _ english: String, _ german: String) {
        (self.last, self.english, self.german) = (last, english, german)
    }
}

private let lines: [Line] = [
    Line(report(7), "7 beer came this season", "7 Bier kamen in dieser Jahreszeit"),
    Line(report(1, of: 1), "1 beer came this season", "1 Bier kam in dieser Jahreszeit"),
    Line(report(2, .treasury), "2 of 7 came: treasury stays above $500", "2 von 7: Kasse bleibt über $500"),
    Line(report(0, .treasury), "None came: treasury stays above $500", "Keine: Kasse bleibt über $500"),
    Line(report(2, .storesHadEnough), "2 of 7 came: the stores had enough", "2 von 7: Die Lager hatten genug"),
    Line(report(0, .storesHadEnough), "None came: the stores had enough", "Keine: Die Lager hatten genug"),
    Line(report(2, .marketHadNoMore), "2 of 7 came: the market had no more", "2 von 7: Der Markt hatte nichts mehr"),
    Line(report(0, .marketHadNoMore), "None came: the market had no more", "Keine: Der Markt hatte nichts mehr")
]

@MainActor
@Test("the line says what came and why not more", arguments: lines)
private func theLineSaysWhatCame(line: Line) throws {
    let session = try deliverySession(age: .renaissance, last: line.last)
    #expect(try delivery(in: session).detail == line.english)
    let inGerman = try Language.$scoped.withValue(.de) { try delivery(in: session) }
    #expect(inGerman.detail == line.german)
}

@MainActor
@Test("scenario: no control outside island games")
func scenarioNoControlOutsideIslandGames() throws {
    let session = try deliverySession(islandGame: false)
    #expect(session.townMarket != nil)
    #expect(session.townMarket?.delivery == nil)
}

@MainActor
@Test("the colony's town center has no control")
func theColonysTownCenterHasNoControl() throws {
    let session = try deliverySession()
    let home = try #require(session.world.regularDelivery?.townCenter)
    let other = try #require(session.world.goodsBuffers(of: .player).first { $0.kind == .townCenter && $0.id != home })
    session.selectedTile = other.anchor
    #expect(session.townMarket != nil)
    #expect(session.townMarket?.delivery == nil)
}

@MainActor
@Test("the switch shows the command that waits, and then what came")
func theSwitchShowsTheWaitingCommand() throws {
    let session = try deliverySession()
    session.setRegularDelivery(true)
    #expect(session.world.pendingCommands == [.setRegularDelivery(true)])
    #expect(try delivery(in: session).isOn)
    #expect(try delivery(in: session).detail == "Up to 3 each season, $32 each")
    _ = session.world.tick()
    #expect(try delivery(in: session).isOn)
    #expect(try delivery(in: session).detail == "3 beer came this season")
    session.setRegularDelivery(false)
    let off = try delivery(in: session)
    #expect(!off.isOn)
    #expect(off.detail == "Up to 3 each season, $32 each")
}

@MainActor
@Test("after the game is over the switch is off limits")
func theSwitchIsDisabledAfterGameOver() throws {
    let session = try deliverySession()
    session.world.economy.gameOver = true
    let closed = try delivery(in: session)
    #expect(!closed.isEnabled)
    session.setRegularDelivery(true)
    #expect(session.world.pendingCommands.isEmpty)
}
