import Testing
@testable import CityCore
@testable import CityUI

// Scenarios from openspec/changes/add-reason-to-sail (platform-shells).

/// Seed 0 on Hard: the colony is Kelpwall, and the rivals hold the other
/// temperate islands, so it is the only place the player's hops grow.
private func islandGame(culture: Culture = .northernEuropean) -> World {
    World.newGame(layout: .archipelago, seed: 0, culture: culture, difficulty: .hard, islandGame: true)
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
