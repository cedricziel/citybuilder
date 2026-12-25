import CityCore
import Foundation
import Testing
@testable import CityPersistence
@testable import CityShell
@testable import CityUI

// Task 6.5 of openspec/changes/safe-town-saves: the list's way to the store.

@MainActor
@Test("a town's history reaches the list, and an earlier save opens as a town of its own")
func historyAndOpeningThroughTheShell() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("town-past-\(UUID().uuidString)")
    let store = SaveStore(baseDirectory: folder)
    let titleStore = AutosaveHub(store: store, terminationNotification: nil).titleStore
    var world = World.newGame()
    let gameID = store.newTownID()
    try store.save(world, gameID: gameID, at: Date(timeIntervalSince1970: 1_700_000_000))
    _ = world.tick()
    try store.save(world, gameID: gameID, at: Date(timeIntervalSince1970: 1_700_000_060))

    let history = titleStore.townHistory(gameID: gameID)
    #expect(history.now?.kind == .now)
    #expect(history.now?.date == world.date)
    let previous = try #require(history.earlier.first { $0.kind == .previous })
    let current = try Data(contentsOf: store.url(for: gameID))

    let copy = try titleStore.openEarlierSave(previous, of: gameID, named: "Saltmere (earlier)")

    #expect(try Data(contentsOf: store.url(for: gameID)) == current)
    #expect(try store.load(gameID: copy).tickCount == 0)
    #expect(titleStore.cachedDetails(gameID: copy)?.name == "Saltmere (earlier)")
}

@MainActor
@Test("a damaged town whose name was never stored goes by its default name, and so does its copy")
func damagedTownWithoutStoredName() async throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("town-nameless-\(UUID().uuidString)")
    let store = SaveStore(baseDirectory: folder)
    let gameID = store.newTownID()
    var world = World.newGame()
    try store.save(world, gameID: gameID, at: Date(timeIntervalSince1970: 1_700_000_000))
    _ = world.tick()
    try store.save(world, gameID: gameID, at: Date(timeIntervalSince1970: 1_700_000_060))
    store.finishUpkeep()
    try Data("damaged".utf8).write(to: store.url(for: gameID))
    try Data("damaged".utf8).write(to: store.backupURL(for: gameID))
    try FileManager.default.removeItem(at: store.infoURL(for: gameID))
    let name = TownNames.preferred(for: gameID)

    let title = TitleScreenViewModel(
        saveStore: AutosaveHub(store: store, terminationNotification: nil).titleStore,
        sessionFactory: { GameSession(world: $0) }
    )
    await title.loadContinueTown()
    #expect(title.continueTown == name)

    title.savedTownsRequested()
    let list = try #require(title.savedTowns)
    await list.loadDetails()
    let town = try #require(list.towns.first { $0.id == gameID })
    #expect(list.title(of: town) == name)

    list.showEarlier(town)
    await list.loadEarlier()
    #expect(list.earlierPage?.townName == name)
    try list.choose(#require(list.earlierPage?.rows.first))
    let copyName = TownName.copy(of: name, taken: [name])
    #expect(list.copyName == copyName)

    await list.openChosen()
    #expect(list.towns.map { list.title(of: $0) } == [copyName, name])
    #expect(title.continueTown?.hasPrefix(copyName) == true)
}
