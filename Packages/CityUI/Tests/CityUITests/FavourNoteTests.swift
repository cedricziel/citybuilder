import Foundation
import Testing
@testable import CityCore
@testable import CityUI

@Test("the order board says what favour is for")
func theOrderBoardSaysWhatFavourIsFor() {
    let alone = World.newGame(layout: .singleIsland, seed: 0, difficulty: .normal)
    #expect(OrdersBoardModel(world: alone).favourNote == "Favour with the Crown makes research cheaper.")

    let among = World.newGame(layout: .archipelago, seed: 0, culture: .northernEuropean, difficulty: .hard)
    #expect(OrdersBoardModel(world: among).favourNote ==
        "Favour with the Crown makes research cheaper, with neighbours it gets you better prices.")
}
