import CityCore
import Foundation
import Testing
@testable import CityPersistence

// Task 7.2 of openspec/changes/safe-town-saves: a town changed on both sides
// is kept twice (design D10).

private extension Harness {
    /// A synced town that was then played here and on another Apple TV.
    func townPlayedTwice(named name: String? = "Saltmere") async throws -> UUID {
        let id = UUID()
        try store.save(world(seed: 1), gameID: id)
        try store.rename(gameID: id, to: name)
        await launchSync().didSave(gameID: id)
        _ = try await client.upload(gameID: id, body: saveBytes(world(seed: 2)), deviceID: "Apple TV")
        try store.save(world(seed: 3), gameID: id)
        return id
    }

    func launched(writingWith writer: FileWriter? = nil) async -> TVLaunchSyncResult {
        let sync = writer.map { sync(writingWith: $0) } ?? launchSync()
        let result = await sync.launch()
        await sync.settle()
        return result
    }

    /// The towns on this device, each with what its save and backup hold.
    func towns() throws -> [UUID: World] {
        try Dictionary(uniqueKeysWithValues: store.listSaves().map { try ($0.gameID, store.load(gameID: $0.gameID)) })
    }

    func name(of gameID: UUID) -> String? {
        store.storedInfo(gameID: gameID).map { $0.name ?? $0.defaultName }
    }
}

@Test("scenario: both changed")
func scenarioBothChanged() async throws {
    let harness = Harness()
    let id = try await harness.townPlayedTwice()
    let playedHere = try harness.store.writeDate(gameID: id)

    let result = await harness.launched()

    let kept = try #require(result.keptTwice.first)
    #expect(result.keptTwice.count == 1)
    #expect(kept.original == id)
    #expect(try harness.towns() == [id: world(seed: 2), kept.copy: world(seed: 3)])
    #expect(harness.backup(of: id) == world(seed: 3))
    #expect(harness.name(of: id) == "Saltmere")
    #expect(harness.name(of: kept.copy) == "Saltmere 2")
    #expect(harness.store.writeDate(gameID: kept.copy) == playedHere)
    #expect(try await harness.store.decode(#require(harness.client.records[id]).body) == world(seed: 2))
    #expect(try await harness.store.decode(#require(harness.client.records[kept.copy]).body) == world(seed: 3))
    #expect(await harness.launchSync().pendingUploads.isEmpty)
    await harness.launchSync().keptTownsSeen(result.keptTwice)
    #expect(await harness.launched() == TVLaunchSyncResult())
}

@Test("scenario: an interrupted conflict adds one town", arguments: 0 ... 5)
func scenarioAnInterruptedConflictAddsOneTown(changesBeforeStopping: Int) async throws {
    let harness = Harness()
    let id = try await harness.townPlayedTwice()

    _ = await harness.launched(writingWith: StoppingWriter(after: changesBeforeStopping))

    #expect(try harness.towns().values.contains(world(seed: 3)))
    _ = await harness.launched()

    let towns = try harness.towns()
    #expect(towns.count == 2)
    #expect(towns[id] == world(seed: 2))
    let copy = try #require(towns.first { $0.key != id })
    #expect(copy.value == world(seed: 3))
    #expect(harness.name(of: copy.key) == "Saltmere 2")
}

@Test("A full disk keeps this device's town until both can be kept")
func aFullDiskKeepsTheLocalTown() async throws {
    let harness = Harness()
    let id = try await harness.townPlayedTwice()

    let full = await harness.launched(writingWith: FullDiskWriter())

    #expect(full.keptTwice.isEmpty)
    #expect(try harness.store.load(gameID: id) == world(seed: 3))
    #expect(try await harness.store.decode(#require(harness.client.records[id]).body) == world(seed: 2))

    let result = await harness.launched()

    #expect(result.keptTwice.map(\.original) == [id])
    #expect(try harness.towns().count == 2)
}

@Test("A disk too full even for a clone changes nothing")
func noRoomForTheCopyDownloadsNothing() async throws {
    let harness = Harness()
    let id = try await harness.townPlayedTwice()

    let result = await harness.launched(writingWith: StoppingWriter(after: 0))

    #expect(result.keptTwice.isEmpty)
    #expect(try harness.towns() == [id: world(seed: 3)])
}

@Test(
    "The second town takes the next free number",
    arguments: [
        ("Saltmere", [], "Saltmere 2"),
        ("Saltmere 2", [], "Saltmere 3"),
        ("Saltmere", ["Saltmere 2"], "Saltmere 3"),
        ("Route 66", [], "Route 66 2"),
        ("Brombeerfelde-Mittelmark", [], "Brombeerfelde-Mittelma 2")
    ]
)
func theSecondTownTakesTheNextFreeNumber(name: String, others: [String], expected: String) async throws {
    let harness = Harness()
    for other in others {
        let id = UUID()
        try harness.store.save(world(), gameID: id)
        try harness.store.rename(gameID: id, to: other)
    }
    _ = try await harness.townPlayedTwice(named: name)

    let kept = try #require(await harness.launched().keptTwice.first)

    #expect(harness.name(of: kept.copy) == expected)
}

@Test("A town without a name of its own gets its default name numbered")
func aDefaultNameIsNumberedToo() async throws {
    let harness = Harness()
    let id = try await harness.townPlayedTwice(named: nil)
    let original = try #require(harness.name(of: id))

    let kept = try #require(await harness.launched().keptTwice.first)

    #expect(harness.name(of: kept.copy) == "\(original) 2")
    #expect(harness.store.storedInfo(gameID: kept.copy)?.name == nil)
}

@Test("A scenario town without a name takes none: the list numbers those")
func anUnnamedScenarioTownTakesNoName() async throws {
    let harness = Harness()
    let id = UUID()
    harness.store.noteScenario("harbor-charter", for: id)
    try harness.store.save(world(seed: 1), gameID: id)
    await harness.launchSync().didSave(gameID: id)
    _ = try await harness.client.upload(gameID: id, body: saveBytes(world(seed: 2)), deviceID: "Apple TV")
    try harness.store.save(world(seed: 3), gameID: id)

    let kept = try #require(await harness.launched().keptTwice.first)

    let original = try #require(harness.store.storedInfo(gameID: id))
    let copy = try #require(harness.store.storedInfo(gameID: kept.copy))
    #expect(copy.name == nil)
    #expect(copy.origin == original.origin)
    // Numbered after the town it came from.
    #expect(copy.created > original.created)
}

@Test("Every town in conflict is reported in one result")
func everyConflictIsReported() async throws {
    let harness = Harness()
    let first = try await harness.townPlayedTwice(named: "Saltmere")
    let second = try await harness.townPlayedTwice(named: "Greenhold")

    let result = await harness.launched()

    #expect(Set(result.keptTwice.map(\.original)) == [first, second])
    #expect(try harness.towns().count == 4)
}

@Test("A damaged save gives way to iCloud's and adds no town")
func aDamagedSaveAddsNoTown() async throws {
    let harness = Harness()
    let id = try await harness.townPlayedTwice()
    let damage = Data("damaged".utf8)
    try damage.write(to: harness.store.url(for: id))

    let result = await harness.launched()

    #expect(result.keptTwice.isEmpty)
    #expect(result.restored == [id])
    #expect(try harness.towns() == [id: world(seed: 2)])
    #expect(try Data(contentsOf: harness.store.damagedURL(for: id)) == damage)
}
