import Testing
@testable import CityCore
@testable import CityUI

// Scenarios from openspec/changes/add-historical-ages.

@MainActor
@Test("scenario: chosen age reaches the world")
func scenarioChosenAgeReachesTheWorld() {
    let dialog = NewGameDialogViewModel()
    #expect(dialog.age == .medieval)
    dialog.age = .industrial
    #expect(dialog.commit()?.age == .industrial)
    dialog.cancel()
    #expect(dialog.age == .medieval)
}

@MainActor
@Test("scenario: medieval banner")
func scenarioMedievalBanner() {
    let session = GameSession(world: World.newGame())
    session.noteBannerEvents(in: [.ageAdvanced(.medieval)])
    #expect(session.banner?.title == "The Medieval age begins")
}

@MainActor
@Test("scenario: quern house leaves the palette")
func scenarioQuernHouseLeavesThePalette() {
    var world = World.newGame()
    world.research.markResearched(.milling)
    let session = GameSession(world: world)
    #expect(!BuildPalette.visibleKinds(isHidden: session.isObsolete).contains(.quernHouse))
    let antiquity = GameSession(world: World.newGame(layout: .singleIsland, seed: 0, age: .antiquity))
    #expect(BuildPalette.visibleKinds(isHidden: antiquity.isObsolete).contains(.quernHouse))
}

@Test("era tech row shows the age it opens and its residents gate")
func eraTechRowShowsTheAgeItOpensAndItsGate() throws {
    let rows = ResearchPanelModel(world: World.newGame(layout: .singleIsland, seed: 0, age: .antiquity)).rows
    let feudal = try #require(rows.first { $0.tech == .feudalOrder })
    #expect(feudal.unlocks == "The Medieval age")
    #expect(feudal.prerequisites == "20 citizens (you have 0)")
    #expect(feudal.state == .locked)
    #expect(rows.first { $0.tech == .milling }?.prerequisites == "Medieval age")
}

// research / Research cost scales with difficulty
// (openspec/changes/slow-the-mid-game).

@Test("the research panel shows the difficulty's cost")
func researchPanelShowsScaledCost() throws {
    let world = World.newGame(layout: .singleIsland, seed: 0, difficulty: .easy)
    let milling = try #require(ResearchPanelModel(world: world).rows.first { $0.tech == .milling })
    #expect(milling.cost == world.researchCost(of: .milling))
    #expect(milling.cost < Tech.milling.cost)
}
