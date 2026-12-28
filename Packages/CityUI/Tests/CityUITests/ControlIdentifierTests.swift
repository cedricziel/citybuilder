import Testing
@testable import CityUI

// What UI tests find controls by, spelled out so that no reflection runs while a panel draws (#946).

@Test("the pause menu's identifiers")
func pauseMenuIdentifiers() {
    let kinds: [PauseMenuAction.Kind] = [.resume, .saveGame, .settings, .quitToTitle, .quit]
    #expect(kinds.map(\.rawValue) == ["resume", "saveGame", "settings", "quitToTitle", "quit"])
}

@MainActor
@Test("the market's amount identifiers")
func marketAmountIdentifiers() {
    #expect(MarketAmount.allCases.map { MarketTarget.amount($0).identifier }
        == ["market.amount.one", "market.amount.five", "market.amount.max"])
}
