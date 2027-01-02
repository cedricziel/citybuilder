import Testing
@testable import CityCore
@testable import CityUI

// platform-shells / A next goal follows First steps and The goal lists what
// merchants need (openspec/changes/show-the-next-goal, M2).

@MainActor
private func rows(_ session: GameSession) -> [FirstStep] {
    session.guideCard?.rows(idiom: .phone) ?? []
}

@MainActor
private func row(_ title: String, _ session: GameSession) throws -> FirstStep {
    try #require(rows(session).first { $0.title == title })
}

@MainActor
@Test("scenario: the card of a town that knows the basics")
func theCardOfATownThatKnowsTheBasics() throws {
    let session = GameSession(world: knowsTheBasics())
    let card = try #require(session.guideCard)

    #expect(card.title == "Next goal: Merchants")
    #expect(card.collapsedText == "Merchants 0/5")
    #expect(card.subtitle == "They pay twice the tax of citizens. A full house moves up once your town has all of this.")
    #expect(card.rows(idiom: .phone).map(\.title) == [
        "Food all year round", "Bake bread", "Weave cloth", "Brew beer", "Make tools"
    ])
}

@MainActor
@Test("scenario: the luxury follows the culture")
func theLuxuryFollowsTheCulture() throws {
    let session = GameSession(world: knowsTheBasics(culture: .mediterranean))

    #expect(session.guideCard?.title == "Next goal: Patricians")
    #expect(try row("Make wine", session).reason.hasSuffix("Vineyard and winery."))
}

@MainActor
@Test("a luxury grown on another island is shipped home")
func theLuxuryFromAnotherIslandIsShipped() throws {
    var world = knowsTheBasics()
    world.islandGame = IslandGame(colonyIslandID: nil)

    let beer = try row("Brew beer", GameSession(world: world))

    #expect(beer.reason.hasSuffix("Hop gardens on the other island, shipped home."))
}

@MainActor
@Test("a shipped luxury with no sailing step left goes to its chain")
func aSailedLuxuryGoesToItsChain() {
    var world = knowsTheBasics()
    world.islandGame = IslandGame(colonyIslandID: nil)
    let session = GameSession(world: world)
    session.sailing.met = Set(SailingSteps.Step.allCases)

    session.follow(.good(.beer), animated: false)

    #expect(session.buildRail.leadingTile == session.world.chain(for: .beer).first.map(BuildItem.building))
}

@MainActor
@Test("every culture's merchant rows have words", arguments: Culture.allCases, [false, true])
func everyCulturesRowsHaveWords(culture: Culture, isIslandGame: Bool) {
    var world = knowsTheBasics(culture: culture)
    if isIslandGame { world.islandGame = IslandGame(colonyIslandID: nil) }

    for row in rows(GameSession(world: world)) {
        #expect(!row.title.hasPrefix("goal."))
        #expect(!row.reason.contains("goal."))
    }
}

@MainActor
@Test("scenario: cloth before its research")
func clothRowBeforeItsResearch() throws {
    let session = GameSession(world: knowsTheBasics())
    let cloth = try row("Weave cloth", session)
    #expect(cloth.reason == "Research Weaving, then sheep farm and weaver.")

    try session.follow(#require(cloth.tap), animated: false)

    #expect(session.hud.researchFocus == .weaving)
}

@MainActor
@Test("scenario: cloth after its research")
func clothRowAfterItsResearch() throws {
    var world = knowsTheBasics()
    world.research.markResearched(.weaving)
    insert(.sheepFarm, at: TileCoordinate(x: 20, y: 20), in: &world)
    let session = GameSession(world: world)
    let cloth = try row("Weave cloth", session)
    #expect(cloth.reason == "Sheep farm and weaver.")

    try session.follow(#require(cloth.tap), animated: false)

    #expect(session.buildRail.leadingTile == .building(.weaver))
    #expect(session.hud.researchFocus == nil)
}

@MainActor
@Test("a row whose chain stands goes to a building with a problem")
func aStandingChainGoesToItsProblem() {
    var world = knowsTheBasics()
    // No road: each of the three has a problem, and the first in the chain is named.
    insert(.grainFarm, at: TileCoordinate(x: 20, y: 4), in: &world)
    insert(.quernHouse, at: TileCoordinate(x: 20, y: 10), in: &world)
    insert(.bakery, at: TileCoordinate(x: 20, y: 16), in: &world)
    let session = GameSession(world: world)

    session.follow(.good(.bread), animated: false)

    #expect(session.selectedTile == TileCoordinate(x: 20, y: 4))
}

@MainActor
@Test("scenario: a town with a next age to reach")
func theAgeCardsRows() {
    let session = GameSession(world: knowsTheBasics(age: .antiquity))

    #expect(session.guideCard?.title == "Next goal: The Middle Ages")
    #expect(session.guideCard?.collapsedText == "Medieval 0/2")
    #expect(session.guideCard?.subtitle == nil)
    #expect(rows(session).map(\.title) == ["20 citizens: you have 18", "Research Feudal Order"])
    #expect(rows(session).map(\.tap) == [.build(.house), .research(.feudalOrder)])
}

@MainActor
@Test("scenario: a hidden guide stays hidden")
func aHiddenGuideStaysHidden() {
    let session = GameSession(world: knowsTheBasics())
    session.firstStepsFlags = MemoryFlags()
    #expect(session.firstStepsMenu == .hideGoal)

    session.chooseFirstStepsMenu()

    #expect(session.guideCard == nil)
    #expect(session.firstStepsMenu == .showGoal)
    session.chooseFirstStepsMenu()
    #expect(session.guideCard?.title == "Next goal: Merchants")
}

@MainActor
@Test("scenario: set sail comes first")
func setSailComesFirst() {
    let session = GameSession(world: knowsTheBasics())
    session.sailing.card = SailingCard(
        chain: Culture.northernEuropean.luxuryChain, islandName: "Ashford", homeName: "Saltmere", met: []
    )

    #expect(session.guideCard?.title == "Set sail")
    session.sailing.card = nil
    #expect(session.guideCard?.title == "Next goal: Merchants")
}

@MainActor
@Test("a scenario's banner for finished First steps still points at the orders")
func aScenarioBannerPointsAtTheOrders() {
    var world = knowsTheBasics()
    world.goals = Scenario.firstHarvest.goals.map { GoalState(goal: $0) }
    world.market = MarketLedger()
    let session = GameSession(world: world)
    session.world.market.record(5, of: .planks, .sold)

    session.step()

    #expect(session.banner?.description == "You know the basics. \"Orders\" in the menu has your next goals.")
}
