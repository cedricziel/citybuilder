import Foundation
import Testing
@testable import CityCore
@testable import CityPersistence

private func tempStore(writer: FileWriter = AtomicDiskWriter()) -> SaveStore {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("town-info-\(UUID().uuidString)")
    return SaveStore(baseDirectory: folder, writer: writer)
}

private func savedTown(atTick ticks: Int = 0) -> World {
    var world = World.newGame()
    for _ in 0 ..< ticks {
        _ = world.tick()
    }
    return world
}

/// Two IDs whose towns would get the same name.
private func clashingIDs() -> (UUID, UUID) {
    var seen: [String: UUID] = [:]
    while true {
        let id = UUID()
        if let other = seen.updateValue(id, forKey: TownNames.preferred(for: id)) { return (other, id) }
    }
}

private func loseInfo(of gameID: UUID, in store: SaveStore, damaged: Bool = false) throws {
    if damaged {
        try Data("not json".utf8).write(to: store.infoURL(for: gameID))
    } else {
        try FileManager.default.removeItem(at: store.infoURL(for: gameID))
    }
}

/// Writes the save without the details, as a build from before them does.
private func writeAsOlderBuild(_ world: World, gameID: UUID, in store: SaveStore) throws {
    let data = try JSONEncoder().encode(SaveFile(world: world, writtenAt: Date()))
    try FileManager.default.createDirectory(at: store.baseDirectory, withIntermediateDirectories: true)
    try data.write(to: store.url(for: gameID))
}

private func rename(_ gameID: UUID, to name: String, in store: SaveStore) throws {
    var info = try #require(store.storedInfo(gameID: gameID))
    info.name = name
    try JSONEncoder().encode(info).write(to: store.infoURL(for: gameID))
}

@Test("scenario: a new town gets an unused name")
func newTownsGetUnusedNames() throws {
    let store = tempStore()
    var names: [String] = []
    for _ in 0 ..< 20 {
        let gameID = store.newTownID()
        try store.save(savedTown(), gameID: gameID)
        try names.append(#require(store.storedInfo(gameID: gameID)).defaultName)
    }

    #expect(Set(names).count == 20)
    #expect(Set(names).isSubset(of: TownNames.all))
}

@Test("scenario: lost details do not hide a town", arguments: [false, true])
func lostDetailsAreRebuilt(damaged: Bool) throws {
    let store = tempStore()
    var towns: [UUID] = []
    for _ in 0 ..< 8 {
        let gameID = store.newTownID()
        try store.save(savedTown(atTick: 3), gameID: gameID)
        towns.append(gameID)
    }
    let before = try towns.map { try #require(store.storedInfo(gameID: $0)) }

    for gameID in towns {
        try loseInfo(of: gameID, in: store, damaged: damaged)
    }
    let after = try towns.reversed().map { try store.townInfo(gameID: $0) }.reversed()

    #expect(after.map(\.defaultName) == before.map(\.defaultName))
    #expect(after.map(\.summary) == before.map(\.summary))
    #expect(store.storedInfo(gameID: towns[0]) == after.first)
}

@Test("towns without details that would share a name get the same names in any order", arguments: [false, true])
func clashesSettleTheSameWay(reversed: Bool) throws {
    let store = tempStore()
    let (first, second) = clashingIDs()
    let ordered = [first, second].sorted { $0.uuidString < $1.uuidString }
    for gameID in ordered {
        try writeAsOlderBuild(savedTown(), gameID: gameID, in: store)
    }

    for gameID in reversed ? ordered.reversed() : ordered {
        _ = try store.townInfo(gameID: gameID)
    }

    let names = try ordered.map { try #require(store.storedInfo(gameID: $0)).defaultName }
    #expect(names[0] == TownNames.preferred(for: ordered[0]))
    #expect(names[1] != names[0])

    try loseInfo(of: ordered[1], in: store)
    #expect(try store.townInfo(gameID: ordered[1]).defaultName == names[1])
}

@Test("the name a player gives one town does not move another town's default name")
func renamingLeavesOtherDefaults() throws {
    let store = tempStore()
    let first = store.newTownID(), second = store.newTownID()
    try store.save(savedTown(), gameID: first)
    try store.save(savedTown(), gameID: second)
    let name = try #require(store.storedInfo(gameID: second)).defaultName

    try rename(first, to: name, in: store)
    try loseInfo(of: second, in: store)

    #expect(try store.townInfo(gameID: second).defaultName == name)
}

@Test("scenario: stale details are refreshed")
func staleDetailsAreRefreshed() throws {
    let store = tempStore()
    let gameID = store.newTownID()
    store.noteScenario("guild-town", for: gameID)
    try store.save(savedTown(), gameID: gameID)
    try rename(gameID, to: "Home", in: store)
    let before = try #require(store.storedInfo(gameID: gameID))

    var later = savedTown(atTick: 5)
    later.age = .renaissance
    try writeAsOlderBuild(later, gameID: gameID, in: store)
    let after = try store.townInfo(gameID: gameID)

    #expect(after.summary.age == .renaissance)
    #expect(after.name == "Home")
    #expect(after.defaultName == before.defaultName)
    #expect(after.origin == .scenario("guild-town"))
    #expect(after.created == before.created)
}

@Test("current details are read without reading the save")
func currentDetailsSkipTheSave() throws {
    let store = tempStore()
    let gameID = store.newTownID()
    try store.save(savedTown(), gameID: gameID)

    #expect(store.currentInfo(gameID: gameID) == store.storedInfo(gameID: gameID))

    try writeAsOlderBuild(savedTown(atTick: 50), gameID: gameID, in: store)
    #expect(store.currentInfo(gameID: gameID) == nil)
}

@Test("details a newer version wrote don't count as current")
func newerDetailsAreNotCurrent() throws {
    let store = tempStore()
    let gameID = store.newTownID()
    try store.save(savedTown(), gameID: gameID)
    var info = try #require(store.storedInfo(gameID: gameID))
    info.saveVersion = SaveFile.currentVersion + 1
    try JSONEncoder().encode(info).write(to: store.infoURL(for: gameID))

    #expect(store.currentInfo(gameID: gameID) == nil)
}

@Test("a save from a newer version keeps the stored name")
func newerSaveKeepsTheName() throws {
    let store = tempStore()
    let gameID = store.newTownID()
    try store.save(savedTown(), gameID: gameID)
    try rename(gameID, to: "Home", in: store)
    try Data("{\"version\": 9999}".utf8).write(to: store.url(for: gameID))

    #expect(throws: SaveError.unknownVersion(9999)) { try store.townInfo(gameID: gameID) }
    #expect(store.storedInfo(gameID: gameID)?.name == "Home")
}

@Test("details of a damaged save come from its backup")
func damagedSaveUsesTheBackup() throws {
    let store = tempStore()
    let gameID = store.newTownID()
    try store.autosave(savedTown(atTick: 1), gameID: gameID)
    try store.autosave(savedTown(atTick: 5), gameID: gameID)
    try Data("not json".utf8).write(to: store.url(for: gameID))

    #expect(try store.townInfo(gameID: gameID).summary.year == savedTown(atTick: 1).date.year)
}

@Test("a town records where it came from")
func originIsRecorded() throws {
    let store = tempStore()
    let free = store.newTownID(), scenario = store.newTownID(), chapter = store.newTownID()
    var chaptered = savedTown()
    chaptered.chapterRules = ChapterRules(chapterID: "guild-charter")

    store.noteScenario("first-harvest", for: scenario)
    try store.save(savedTown(), gameID: free)
    try store.save(savedTown(), gameID: scenario)
    try store.save(chaptered, gameID: chapter)

    #expect(store.storedInfo(gameID: free)?.origin == .freePlay)
    #expect(store.storedInfo(gameID: scenario)?.origin == .scenario("first-harvest"))
    #expect(store.storedInfo(gameID: chapter)?.origin == .chapter("guild-charter"))
}

@Test("the summary holds the result and the goals that count")
func summaryHoldsResultAndGoals() {
    var game = savedTown()
    game.goals = [
        GoalState(goal: .population(10, atLeast: .peasants), isMet: true),
        GoalState(goal: .population(20, atLeast: .peasants)),
        GoalState(goal: .population(30, atLeast: .peasants), isMet: true, isBonus: true)
    ]

    let running = TownInfo.Summary(world: game)
    #expect(running.outcome == .running)
    #expect(running.goalsMet == 1)
    #expect(running.goalsTotal == 2)

    game.scenarioWon = true
    #expect(TownInfo.Summary(world: game).outcome == .won)

    game.scenarioWon = false
    game.scenarioLoss = .bankruptcy
    #expect(TownInfo.Summary(world: game).outcome == .lost)
}

@Test("a save succeeds when its details can't be written")
func failedDetailsDoNotFailTheSave() throws {
    let writer = RefusingWriter()
    let store = tempStore(writer: writer)
    let gameID = store.newTownID()
    writer.refused = store.infoURL(for: gameID)

    try store.save(savedTown(atTick: 3), gameID: gameID)

    #expect(try store.load(gameID: gameID).tickCount == 3)
    #expect(store.storedInfo(gameID: gameID) == nil)
}

@Test("deleting a town removes its details")
func deletingRemovesDetails() throws {
    let store = tempStore()
    let gameID = store.newTownID()
    try store.save(savedTown(), gameID: gameID)

    try store.delete(gameID: gameID)

    #expect(!FileManager.default.fileExists(atPath: store.infoURL(for: gameID).path))
    #expect(try store.listSaves().isEmpty)
}

@Test("town names are short, unique and no island's")
func townNamesAreTheirOwn() {
    #expect(TownNames.all.count == 64)
    #expect(Set(TownNames.all).count == TownNames.all.count)
    #expect(TownNames.all.allSatisfy { $0.count <= 14 })
    #expect(Set(TownNames.all).isDisjoint(with: IslandNameTable.entries))
}

@Test("a name keeps its place for an ID across launches")
func preferredNameIsStable() throws {
    let id = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000001"))

    #expect(TownNames.preferred(for: id) == TownNames.all[TownNames.index(for: id)])
    #expect(TownNames.index(for: id) == 50)
}

@Test("towns past the end of the list get a number")
func namesRunOut() {
    let ids = (0 ..< TownNames.all.count + 1).map { _ in UUID() }

    let names = TownNames.assign(to: ids, avoiding: [])

    #expect(Set(names.values).count == ids.count)
    #expect(names.values.filter { $0.hasSuffix(" 2") }.count == 1)
}

@Test("details of a loaded town are kept without reading its save")
func loadedTownNeedsNoRead() throws {
    let store = tempStore()
    let gameID = store.newTownID()
    try store.save(savedTown(), gameID: gameID)
    let name = try #require(store.storedInfo(gameID: gameID)).defaultName
    try loseInfo(of: gameID, in: store)
    try Data("not a save".utf8).write(to: store.url(for: gameID))

    let info = try #require(store.townInfo(gameID: gameID, loaded: savedTown()))

    #expect(info.defaultName == name)
    #expect(store.storedInfo(gameID: gameID) == info)
}
