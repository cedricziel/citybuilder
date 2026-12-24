import Testing
@testable import CityCore

// What a town's stored details take from the world. Change `safe-town-saves` (D6).

@Test("the player's population counts the residents of the player's houses")
func playerPopulationCountsResidents() {
    var world = World.newGame()
    #expect(world.playerPopulation == 0)

    var house = HousePopulation()
    house.population = 3
    world.populations[EntityID(raw: 1)] = house
    house.population = 4
    world.populations[EntityID(raw: 2)] = house

    #expect(world.playerPopulation == 7)
}

@Test("a town is lost when it is bankrupt or its scenario was lost")
func townIsLost() {
    var bankrupt = World.newGame()
    #expect(!bankrupt.isLost)
    bankrupt.economy.gameOver = true
    #expect(bankrupt.isLost)

    var beaten = World.newGame()
    beaten.scenarioLoss = .deadline
    #expect(beaten.isLost)
}
