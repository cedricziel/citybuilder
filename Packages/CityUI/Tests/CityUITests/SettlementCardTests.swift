import CoreGraphics
import Testing
@testable import CityCore
@testable import CityUI

/// An island game with islands to settle, as New Game will make it.
@MainActor
struct SettlingGame {
    let session: GameSession
    /// The island on offer, and one that comes later.
    let first, later: IslandID

    /// `reachable: false` leaves every island without a way there.
    init(money: Int64 = 11640, reachable: Bool = true) throws {
        var world = World.newGame(
            layout: .archipelago, seed: 0, difficulty: .normal, islandGame: true, islandsToSettle: true
        )
        world.economy.balance = money
        if !reachable {
            for index in world.islandsToSettle.indices {
                world.islandGame?.islandsToSettle?[index].landingTile = nil
            }
        }
        first = try #require(world.settlementOffer?.islandID)
        later = try #require(world.islandsToSettle.map(\.islandID).first { $0 != world.settlementOffer?.islandID })
        session = GameSession(world: world)
    }

    var name: String {
        session.islandName(first)
    }

    var card: SettlementCard? {
        session.settlementCard
    }

    var offer: SettlementCard.Offer? {
        if case let .offer(offer) = card?.content { offer } else { nil }
    }

    var voyage: SettlementCard.Voyage? {
        if case let .voyage(voyage) = card?.content { voyage } else { nil }
    }

    /// How often `command` waits for the next tick; rivals queue theirs beside it.
    func orders(_ command: Command) -> Int {
        session.world.pendingCommands.count { $0 == command }
    }

    func tap(_ island: IslandID) throws {
        try session.handleTap(at: #require(session.world.settlementSite(on: island)))
    }
}

@MainActor
@Test("scenario: what the player reads before paying")
func scenarioWhatThePlayerReadsBeforePaying() throws {
    let game = try SettlingGame()
    #expect(game.card == nil)
    try game.tap(game.first)

    let card = try #require(game.card)
    #expect(card.title == game.name)
    #expect(card.caption == "Nobody lives here yet")
    let offer = try #require(game.offer)
    #expect(offer.settlers == "Settlers, a ship, 40 wood and 20 planks")
    #expect(offer.priceText == "$10,000")
    #expect(offer.staysText == "$1,640")
    #expect(offer.sendTitle == "Send settlers · $10,000")
    #expect(offer.canSend)
    #expect(offer.missingText == nil)
    #expect(!game.session.isPaused)
    #expect(game.session.phonePanel == .callout)
}

@MainActor
@Test("scenario: too early")
func scenarioTooEarly() throws {
    let game = try SettlingGame(money: 5640)
    try game.tap(game.first)

    let offer = try #require(game.offer)
    #expect(offer.missingText == "$5,360 more and they can sail")
    #expect(offer.reserveText == "The island costs $10,000. $1,000 always stays in your till.")
    #expect(abs(offer.fill - 5640.0 / 11000) < 0.001)
    #expect(offer.sendTitle == nil)
    game.session.sendSettlers()
    #expect(game.orders(.settleIsland(game.first)) == 0)
}

@MainActor
@Test("scenario: another island comes first")
func scenarioAnotherIslandComesFirst() throws {
    let game = try SettlingGame()
    try game.tap(game.later)

    let card = try #require(game.card)
    #expect(card.title == game.session.islandName(game.later))
    #expect(card.content == .later(first: game.name))
    #expect(card.laterText == "\(game.name) comes first")
}

@MainActor
@Test("a tap on the island moves the map to it")
func aTapOnTheIslandMovesTheMapThere() throws {
    let game = try SettlingGame()
    let site = try #require(game.session.world.settlementSite(on: game.first))
    #expect(game.session.cameraGlide == nil)
    try game.tap(game.first)
    #expect(game.session.cameraGlide != nil)
    #expect(game.session.selectedTile == site)

    game.session.dismissSettlementCard()
    #expect(game.card == nil)
    #expect(game.session.selectedTile == nil)
}

@MainActor
@Test("an armed tool puts the offer away")
func anArmedToolPutsTheOfferAway() throws {
    let game = try SettlingGame()
    try game.tap(game.first)
    game.session.selectedTool = .demolish
    #expect(game.card == nil)
}

@MainActor
@Test("scenario: call back")
func scenarioCallBack() throws {
    let game = try SettlingGame()
    try game.tap(game.first)
    game.session.sendSettlers()
    #expect(game.offer?.canSend == false, "the order waits for its tick")
    game.session.sendSettlers()
    #expect(game.orders(.settleIsland(game.first)) == 1)
    game.session.step()

    let voyage = try #require(game.voyage)
    #expect(game.card?.title == "Settlers sail to \(game.name)")
    #expect(voyage.seconds > 0 && voyage.seconds.isMultiple(of: 5))
    #expect(voyage.text == "They land in about \(voyage.seconds) seconds. If you call them back, your $10,000 comes back too.")
    #expect(!voyage.isCallingBack)

    game.session.recallSettlers()
    game.session.recallSettlers()
    #expect(game.orders(.recallSettlers) == 1)
    #expect(game.voyage?.isCallingBack == true)
    game.session.step()

    let card = try #require(game.card)
    #expect(card.title == "Your settlers are back")
    #expect(card.backText == "$10,000 is in your till again. \(game.name) can wait.")
    game.session.dismissSettlementCard()
    #expect(game.card == nil)
    try game.tap(game.first)
    #expect(game.offer?.sendTitle == "Send settlers · $10,000")
}

@MainActor
@Test("the voyage card follows the ship, and another island waits")
func theVoyageCardFollowsTheShip() throws {
    let game = try SettlingGame()
    try game.tap(game.first)
    game.session.sendSettlers()
    game.session.step()
    try game.tap(game.later)
    #expect(game.card?.content == .later(first: game.name))

    try game.tap(game.first)
    let ship = try #require(game.session.world.settlerVoyage?.shipID)
    game.session.followSettlers()
    #expect(game.card == nil)
    #expect(game.session.shipFollow?.ship == ship)
}

@MainActor
@Test("settlers who come back on their own are told when the island is looked at")
func settlersWhoComeBackAreToldOnTheIsland() throws {
    let game = try SettlingGame()
    game.session.noteSettlementEvents(in: [.settlersReturned(island: game.first, refund: 10000, calledBack: false)])
    #expect(game.card?.content == .back(paid: 10000), "nothing else is open")

    let busy = try SettlingGame()
    busy.session.selectedTool = .demolish
    busy.session.noteSettlementEvents(in: [.settlersReturned(island: busy.first, refund: 10000, calledBack: false)])
    #expect(busy.session.selectedTile == nil, "an armed tool is left alone")
    busy.session.clearTool()
    try busy.tap(busy.first)
    #expect(busy.card?.content == .back(paid: 10000))
    try busy.tap(busy.later)
    try busy.tap(busy.first)
    #expect(busy.offer != nil, "told once")
}

@MainActor
@Test("a game without islands to settle has no card")
func aGameWithoutIslandsToSettleHasNoCard() {
    let session = GameSession(world: World.newGame(layout: .archipelago, seed: 0, difficulty: .normal, islandGame: true))
    for tile in session.world.tileToIslandMap().keys where tile.x.isMultiple(of: 7) && tile.y.isMultiple(of: 7) {
        session.handleTap(at: tile)
        #expect(session.settlementCard == nil)
    }
}

@MainActor
@Test("building on an island to settle names it")
func buildingOnAnIslandToSettleNamesIt() throws {
    let game = try SettlingGame()
    #expect(
        PlacementRejectionText.message(for: .nobodyLives(on: game.first), in: game.session.world)
            == "Nobody lives on \(game.name) yet. Send settlers first."
    )
}

@MainActor
@Test("an island no ship can reach says so, with the money or without", arguments: [11640, 5640] as [Int64])
func anIslandNoShipCanReachSaysSo(money: Int64) throws {
    let game = try SettlingGame(money: money, reachable: false)
    try game.tap(game.first)
    #expect(game.card?.content == .noWay)
    #expect(game.card?.noWayText == "No ship can reach \(game.name).")
}
