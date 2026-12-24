import CityCore
import Foundation
import Testing
@testable import CityUI

@MainActor
private func wonSession() -> GameSession {
    let session = GameSession(world: World.newGame())
    session.isWinSheetPresented = true
    return session
}

private struct DiskFull: Error {}

@MainActor
@Test("Quit to Title on the win sheet saves before it leaves")
func winSheetQuitSavesFirst() throws {
    let session = wonSession()
    var calls: [String] = []
    let config = PauseMenuConfig(
        platform: .iOS,
        onSaveGame: { calls.append("save") },
        onQuitToTitle: { calls.append("quit") }
    )

    let quit = try #require(ScenarioWonView.quitToTitle(from: session, pauseMenu: config))
    quit()

    #expect(calls == ["save", "quit"])
}

@MainActor
@Test("a failed save keeps the won game open and says so")
func winSheetQuitKeepsTheGameOnAFailedSave() throws {
    let session = wonSession()
    var quits = 0
    let config = PauseMenuConfig(
        platform: .iOS,
        onSaveGame: { throw DiskFull() },
        onQuitToTitle: { quits += 1 }
    )

    let quit = try #require(ScenarioWonView.quitToTitle(from: session, pauseMenu: config))
    quit()

    #expect(quits == 0)
    #expect(!session.isWinSheetPresented)
    #expect(session.bannerState?.banner.title == GameText.string("banner.saveFailed.title"))
}

@MainActor
@Test("the win sheet offers Quit to Title only when the pause menu does")
func winSheetQuitNeedsATitleToGoTo() {
    let session = wonSession()
    #expect(ScenarioWonView.quitToTitle(from: session, pauseMenu: nil) == nil)
    #expect(ScenarioWonView.quitToTitle(from: session, pauseMenu: PauseMenuConfig(platform: .mac, onSaveGame: {})) == nil)
}

private func bankruptWorld() throws -> World {
    let data = try JSONEncoder().encode(World.newGame())
    var object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    var economy = try #require(object["economy"] as? [String: Any])
    economy["gameOver"] = true
    object["economy"] = economy
    return try JSONDecoder().decode(World.self, from: JSONSerialization.data(withJSONObject: object))
}

@MainActor
@Test("a town gone bankrupt under the win sheet keeps its last live save")
func winSheetQuitLeavesALostTownsSaveAlone() throws {
    let session = try GameSession(world: bankruptWorld())
    var calls: [String] = []
    let config = PauseMenuConfig(
        platform: .iOS,
        onSaveGame: { calls.append("save") },
        onQuitToTitle: { calls.append("quit") }
    )

    let quit = try #require(ScenarioWonView.quitToTitle(from: session, pauseMenu: config))
    quit()

    #expect(calls == ["quit"])
}
