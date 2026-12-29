import Testing
@testable import CityCore
@testable import CityUI

// Scenarios from openspec/changes/add-reason-to-sail (platform-shells).

/// Seed 0: the colony is Kelpwall.
private func islandGame(culture: Culture = .northernEuropean) -> World {
    World.newGame(layout: .archipelago, seed: 0, culture: culture, islandGame: true)
}

@Test("scenario: hops name kelpwall")
func scenarioHopsNameKelpwall() throws {
    let world = islandGame()
    let home = try #require(world.homeIslandID(in: world.tileToIslandMap()))
    #expect(
        PlacementRejectionText.message(for: .wrongClimate(.hopGarden, on: home), in: world)
            == "Hops don't grow here. They grow on Kelpwall."
    )
}

private let gardensWithAClimate = BuildingKind.allCases.filter { $0.climate != nil }

@Test("every crop with a climate has its own refusal", arguments: gardensWithAClimate)
func everyCropWithAClimateHasItsOwnRefusal(garden: BuildingKind) throws {
    let world = try islandGame(culture: #require(garden.culture))
    let home = try #require(world.homeIslandID(in: world.tileToIslandMap()))
    let message = PlacementRejectionText.message(for: .wrongClimate(garden, on: home), in: world)
    #expect(message.contains("Kelpwall"), "\(message)")
}

// openspec/changes/settle-a-new-island: an island to settle takes no buildings.
@Test("an island nobody lives on says so")
func anIslandNobodyLivesOnSaysSo() throws {
    let world = islandGame()
    let home = try #require(world.homeIslandID(in: world.tileToIslandMap()))
    let rejection = PlacementRejection.nobodyLives(on: home)
    let name = PortHomeSection.islandName(home, in: world)
    #expect(PlacementRejectionText.message(for: rejection, in: world) == "Nobody lives on \(name) yet. Send settlers first.")
    #expect(PlacementRejectionText.message(for: rejection) == "Nobody lives on this island yet")
    #expect(GameText.string("placement.nobodyLives", in: .de) == "Auf dieser Insel wohnt noch niemand")
}
