import Testing
@testable import CityCore
@testable import CityUI

// platform-shells / New Game offers rival towns, openspec/changes/add-reason-to-sail.
// "Toggle reaches the world" and "Island Rivalry locks the layout" are in RivalTownsUITests.

@MainActor
private func dialog(_ layout: WorldLayout) -> NewGameDialogViewModel {
    let dialog = NewGameDialogViewModel()
    dialog.layout = layout
    return dialog
}

@MainActor
@Test("a sandbox among islands is an island game")
func sandboxAmongIslandsIsAnIslandGame() throws {
    let islands = dialog(.archipelago)
    #expect(try #require(islands.commit()).isIslandGame)
    islands.rivalTowns = false
    let alone = try #require(islands.commit())
    #expect(alone.isIslandGame)
    #expect(alone.rivals.isEmpty)
}

/// platform-shells / New island games have islands to settle, openspec/changes/settle-a-new-island.
@MainActor
@Test("scenario: a new island game offers an island", arguments: [true, false])
func scenarioANewIslandGameOffersAnIsland(rivalTowns: Bool) throws {
    let islands = dialog(.archipelago)
    islands.rivalTowns = rivalTowns
    #expect(try #require(islands.commit()).settlementOffer != nil)
}

@MainActor
@Test("scenario: one island is one tap away")
func scenarioOneIslandIsOneTapAway() throws {
    let viewModel = dialog(.archipelago)
    viewModel.layout = .singleIsland
    var before = World.newGame(
        layout: .singleIsland, seed: 0, culture: .northernEuropean, age: .medieval, difficulty: .normal,
        rivals: true, seasonalEvents: true
    )
    before.camera.setZoom(StartZoom.zoom(for: HUDMetrics.idiom))
    let world = try #require(viewModel.commit())
    #expect(!world.isIslandGame)
    #expect(world == before)
}

@MainActor
@Test("scenario: scenarios are no island games")
func scenarioScenariosAreNoIslandGames() throws {
    let viewModel = dialog(.singleIsland)
    viewModel.mode = .scenario
    viewModel.scenario = .islandRivalry
    let world = try #require(viewModel.commit())
    #expect(world.layout == .archipelago)
    #expect(!world.isIslandGame)
}

@MainActor
@Test("the line under World says what the chosen one starts with")
func lineUnderWorld() {
    #expect(dialog(.archipelago).layoutLine
        == "Your town by the coast, a ship at anchor, and a second island of yours where other crops grow. "
        + "Later you can send settlers to more islands.")
    #expect(dialog(.singleIsland).layoutLine == "One large island for your town, no ships needed.")
    Language.$scoped.withValue(.de) {
        #expect(dialog(.archipelago).layoutLine
            == "Deine Stadt an der Küste, ein Schiff vor Anker und eine zweite Insel, auf der anderes wächst. "
            + "Später kannst du Siedler auf weitere Inseln schicken.")
        #expect(dialog(.singleIsland).layoutLine == "Eine große Insel für deine Stadt, ganz ohne Schiffe.")
    }
}

@MainActor
@Test("a scenario has no line under World", arguments: [WorldLayout.singleIsland, .archipelago])
func scenarioHasNoLine(layout: WorldLayout) {
    let viewModel = dialog(layout)
    viewModel.mode = .scenario
    #expect(viewModel.layoutLine == nil)
}

@Test(
    "the dialog calls the layouts Islands and One island",
    arguments: [
        ("newGame.worldLayout", "World", "Welt"),
        ("newGame.archipelago", "Islands", "Inseln"),
        ("newGame.singleIsland", "One island", "Eine Insel")
    ]
)
func layoutNames(key: String, english: String, german: String) {
    #expect(GameText.string(key, in: .en) == english)
    #expect(GameText.string(key, in: .de) == german)
}
