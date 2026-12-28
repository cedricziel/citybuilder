import Foundation
import Testing
@testable import CityCore
@testable import CityUI

@Test("research says how much knowledge the town has and what makes it")
func researchSaysWhatKnowledgeIs() {
    var world = World.newGame(layout: .singleIsland, seed: 0, difficulty: .normal)
    world.research.knowledge = 12
    let model = ResearchPanelModel(world: world)
    #expect(model.knowledgeTitle == "Knowledge: 12")
    #expect(model.knowledgeSource == "Libraries make it over time, and so do citizens and higher.")

    world.research.current = .weaving
    world.research.knowledge = 0
    world.research.progress = 30
    #expect(ResearchPanelModel(world: world).knowledgeTitle == "Knowledge: 30")
}
