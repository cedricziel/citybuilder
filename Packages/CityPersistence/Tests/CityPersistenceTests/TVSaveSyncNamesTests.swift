import CityCore
import Foundation
import Testing
@testable import CityPersistence

// Task 7.4 of openspec/changes/safe-town-saves: a town's name and origin sync
// with its record (design D11).

private let earlier = Date(timeIntervalSinceReferenceDate: 800_000_000)
private let later = earlier.addingTimeInterval(60)

/// Two Apple TVs on one iCloud account, both holding the same town.
private struct TwoTVs {
    let one: Harness
    let two: Harness
    let id = UUID()

    init(scenario: String? = nil) async throws {
        one = Harness()
        two = Harness(client: one.client)
        if let scenario { one.store.noteScenario(scenario, for: id) }
        try one.store.save(world(seed: 1), gameID: id)
        await one.launched()
        await two.launched()
    }
}

private extension Harness {
    @discardableResult
    func launched(client: (any CloudKitClient)? = nil) async -> TVLaunchSyncResult {
        let sync = launchSync(client: client)
        let result = await sync.launch()
        await sync.settle()
        return result
    }

    func name(of gameID: UUID) -> String? {
        store.storedInfo(gameID: gameID)?.name
    }

    func shownName(of gameID: UUID) -> String? {
        store.storedInfo(gameID: gameID).map { $0.name ?? $0.defaultName }
    }

    func rename(_ gameID: UUID, to name: String?, at date: Date = later) throws {
        try store.rename(gameID: gameID, to: name, at: date)
    }

    func loseDetails(of gameID: UUID) throws {
        try FileManager.default.removeItem(at: store.infoURL(for: gameID))
    }
}

@Test("scenario: a rename alone")
func aRenameShowsElsewhere() async throws {
    let tvs = try await TwoTVs()
    try backdateLocalSave(tvs.two, gameID: tvs.id)
    let bytes = try tvs.two.bytes(of: tvs.id)
    let written = tvs.two.store.writeDate(gameID: tvs.id)

    try tvs.one.rename(tvs.id, to: "Saltmere")
    await tvs.one.launched()
    let result = await tvs.two.launched()

    #expect(tvs.two.name(of: tvs.id) == "Saltmere")
    #expect(result == TVLaunchSyncResult())
    #expect(try tvs.two.bytes(of: tvs.id) == bytes)
    #expect(tvs.two.store.writeDate(gameID: tvs.id) == written)
    #expect(!tvs.two.store.writer.exists(at: tvs.two.store.backupURL(for: tvs.id)))
}

@Test("a rename uploads as soon as sync hears of it")
func aRenameUploadsAtOnce() async throws {
    let tvs = try await TwoTVs()
    let sync = tvs.one.launchSync()
    _ = await sync.launch()

    try tvs.one.rename(tvs.id, to: "Saltmere")
    await sync.didSave(gameID: tvs.id)
    await sync.settle()
    await tvs.two.launched()

    #expect(tvs.two.name(of: tvs.id) == "Saltmere")
    #expect(await sync.pendingUploads.isEmpty)
}

@Test("scenario: the later rename wins", arguments: [false, true])
func scenarioTheLaterRenameWins(laterSyncsFirst: Bool) async throws {
    let tvs = try await TwoTVs()
    try tvs.one.rename(tvs.id, to: "Saltmere", at: earlier)
    try tvs.two.rename(tvs.id, to: "Eastwick", at: later)

    for tv in laterSyncsFirst ? [tvs.two, tvs.one] : [tvs.one, tvs.two] {
        await tv.launched()
    }
    await tvs.one.launched()
    await tvs.two.launched()

    #expect(tvs.one.name(of: tvs.id) == "Eastwick")
    #expect(tvs.two.name(of: tvs.id) == "Eastwick")
}

/// Two renames in the same second, or two from before renames were dated.
@Test("a tie is settled the same way on both Apple TVs", arguments: [earlier, nil])
func aTieSettles(date: Date?) async throws {
    let tvs = try await TwoTVs()
    for (tv, name) in [(tvs.one, "Saltmere"), (tvs.two, "Eastwick")] {
        try tv.rename(tvs.id, to: name, at: date ?? earlier)
        if date == nil { try tv.store.editInfo(gameID: tvs.id) { $0["renamedAt"] = nil } }
    }
    await tvs.one.launched()
    await tvs.two.launched()
    await tvs.one.launched()
    let settled = try #require(await tvs.one.client.records[tvs.id]).changeTag

    await tvs.two.launched()
    await tvs.one.launched()

    #expect(await tvs.one.client.records[tvs.id]?.changeTag == settled)
    #expect(tvs.one.name(of: tvs.id) == tvs.two.name(of: tvs.id))
}

@Test("a town given its original name back gets it on the other Apple TV too")
func anOriginalNameSyncs() async throws {
    let tvs = try await TwoTVs()
    try tvs.one.rename(tvs.id, to: "Saltmere", at: earlier)
    await tvs.one.launched()
    await tvs.two.launched()

    try tvs.one.rename(tvs.id, to: nil)
    await tvs.one.launched()
    await tvs.two.launched()

    #expect(tvs.two.name(of: tvs.id) == nil)
}

@Test("lost details come back from the record", arguments: [false, true])
func lostDetailsComeBack(savedSince: Bool) async throws {
    let tvs = try await TwoTVs()
    try tvs.one.rename(tvs.id, to: "Saltmere")
    await tvs.one.launched()

    try tvs.one.loseDetails(of: tvs.id)
    if savedSince { try tvs.one.store.save(world(seed: 4), gameID: tvs.id) }
    await tvs.one.launched()
    await tvs.two.launched()

    #expect(tvs.one.name(of: tvs.id) == "Saltmere")
    #expect(tvs.two.name(of: tvs.id) == "Saltmere")
}

@Test("a purged Apple TV downloads the town with its name and origin")
func aPurgedAppleTVGetsNameAndOrigin() async throws {
    let tvs = try await TwoTVs(scenario: "coastal")
    try tvs.one.rename(tvs.id, to: "Saltmere")
    await tvs.one.launched()

    try FileManager.default.removeItem(at: tvs.one.store.baseDirectory)
    await tvs.one.launched()

    #expect(tvs.one.name(of: tvs.id) == "Saltmere")
    #expect(tvs.one.store.storedInfo(gameID: tvs.id)?.origin == .scenario("coastal"))
}

@Test("scenario: newer play keeps a name")
func newerPlayKeepsTheNewName() async throws {
    let tvs = try await TwoTVs()
    try tvs.one.rename(tvs.id, to: "Old", at: earlier)
    await tvs.one.launched()
    await tvs.two.launched()
    let sync = tvs.two.launchSync()
    _ = await sync.launch()
    await sync.settle()
    try tvs.one.rename(tvs.id, to: "Saltmere", at: later)
    await tvs.one.launched()

    try tvs.two.store.save(world(seed: 2), gameID: tvs.id)
    await sync.didSave(gameID: tvs.id)
    await sync.settle()

    let record = try #require(await tvs.one.client.records[tvs.id])
    #expect(try tvs.two.store.decode(record.body) == world(seed: 2))
    #expect(record.label?.name == "Saltmere")
    #expect(tvs.two.name(of: tvs.id) == "Saltmere")
}

@Test("a launch with nothing new downloads nothing")
func nothingNewDownloadsNothing() async throws {
    let tvs = try await TwoTVs()
    try tvs.one.rename(tvs.id, to: "Saltmere")
    await tvs.one.launched()
    await tvs.two.launched()
    let client = ScriptedClient(inner: tvs.one.client)

    await tvs.one.launched(client: client)
    await tvs.two.launched(client: client)

    #expect(await client.fetchCalls == 0)
}

@Test("a town renamed here and played elsewhere stays one town", arguments: [false, true])
func aRenameIsNoConflict(playedHereToo: Bool) async throws {
    let tvs = try await TwoTVs()
    try tvs.one.rename(tvs.id, to: "Saltmere")
    await tvs.one.launched()
    // The other one has not heard of the name, and only played.
    if playedHereToo {
        try tvs.two.store.save(world(seed: 2), gameID: tvs.id)
    }

    let result = await tvs.two.launched()

    #expect(result.keptTwice.isEmpty)
    #expect(try tvs.two.store.listSaves().count == 1)
    #expect(tvs.two.name(of: tvs.id) == "Saltmere")
    #expect(try await tvs.two.store.decode(#require(tvs.one.client.records[tvs.id]).body)
        == world(seed: playedHereToo ? 2 : 1))
}

@Test("a rename elsewhere doesn't move play off the town")
@MainActor
func aRenameDoesNotMovePlay() async throws {
    let tvs = try await TwoTVs()
    let sync = tvs.two.launchSync()
    _ = await sync.launch()
    await sync.settle()
    var moved = false
    await sync.onConflictInPlay { _ in
        moved = true
        return nil
    }
    try tvs.one.rename(tvs.id, to: "Saltmere")
    await tvs.one.launched()

    try tvs.two.store.save(world(seed: 2), gameID: tvs.id)
    await sync.didSave(gameID: tvs.id)
    await sync.settle()

    #expect(!moved)
    #expect(tvs.two.name(of: tvs.id) == "Saltmere")
    #expect(await sync.pendingUploads.isEmpty)
}

@Test("a town kept twice has the same two names on the other Apple TV", arguments: ["Saltmere", nil])
func aKeptCopyKeepsItsName(name: String?) async throws {
    let tvs = try await TwoTVs()
    if let name {
        try tvs.one.rename(tvs.id, to: name)
        await tvs.one.launched()
        await tvs.two.launched()
    }
    try tvs.one.store.save(world(seed: 2), gameID: tvs.id)
    await tvs.one.launched()
    try tvs.two.store.save(world(seed: 3), gameID: tvs.id)

    let copy = try #require(await tvs.two.launched().keptTwice.first).copy
    await tvs.one.launched()

    let secondName = try #require(tvs.two.shownName(of: copy))
    #expect(secondName.hasSuffix(" 2"))
    #expect(tvs.one.shownName(of: copy) == secondName)
    #expect(tvs.one.shownName(of: tvs.id) == tvs.two.shownName(of: tvs.id))
}
