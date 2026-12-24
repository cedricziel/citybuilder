import CityCore
import Foundation
import Testing
@testable import CityPersistence

// Task 7.2 of openspec/changes/safe-town-saves: another Apple TV changed the
// town being played (design D10).

/// Stands for the app: the town being played, which sync moves aside.
@MainActor
private final class Play {
    var town: UUID?
    private let store: SaveStore

    init(store: SaveStore) {
        self.store = store
    }

    func move(off gameID: UUID) -> UUID? {
        guard town == gameID, let copy = try? store.keepCopy(of: gameID) else { return nil }
        store.retire(gameID: gameID)
        town = copy
        return copy
    }
}

/// A launched sync, a synced town that another Apple TV then played, and the
/// play that sync asks to move aside.
private struct Playing {
    let sync: TVSaveSync
    let play: Play
    let id: UUID
}

@MainActor
private func playedElsewhere(
    _ harness: Harness, writingWith writer: FileWriter? = nil
) async throws -> Playing {
    let id = UUID()
    try harness.store.save(world(seed: 1), gameID: id)
    try harness.store.rename(gameID: id, to: "Saltmere")
    await harness.launchSync().didSave(gameID: id)
    let sync = writer.map { harness.sync(writingWith: $0) } ?? harness.launchSync()
    _ = await sync.launch()
    await sync.settle()
    _ = try await harness.client.upload(gameID: id, body: saveBytes(world(seed: 2)), deviceID: "Apple TV")
    let play = Play(store: harness.playStore(writingWith: writer))
    await sync.onConflictInPlay { play.move(off: $0) }
    return Playing(sync: sync, play: play, id: id)
}

private extension Harness {
    func playStore(writingWith writer: FileWriter?) -> SaveStore {
        writer.map { SaveStore(baseDirectory: store.baseDirectory, writer: $0) } ?? store
    }

    func saved(_ gameID: UUID, _ seed: UInt64, _ sync: TVSaveSync) async throws {
        try store.save(world(seed: seed), gameID: gameID)
        await sync.didSave(gameID: gameID)
        await sync.settle()
    }

    func allTowns() throws -> [UUID: World] {
        try Dictionary(uniqueKeysWithValues: store.listSaves().map { try ($0.gameID, store.load(gameID: $0.gameID)) })
    }

    func inCloud(_ gameID: UUID) async throws -> World {
        try store.decode(#require(await client.records[gameID]).body)
    }
}

@Test("scenario: a conflict during play")
@MainActor
func scenarioAConflictDuringPlay() async throws {
    let harness = Harness()
    let playing = try await playedElsewhere(harness)
    let (sync, play, id) = (playing.sync, playing.play, playing.id)
    play.town = id

    try await harness.saved(id, 3, sync)

    let copy = try #require(play.town)
    try #require(copy != id)
    #expect(try harness.allTowns() == [id: world(seed: 2), copy: world(seed: 3)])
    #expect(harness.store.storedInfo(gameID: copy)?.name == "Saltmere 2")

    try await harness.saved(copy, 4, sync)

    #expect(try await harness.inCloud(copy) == world(seed: 4))
    #expect(try await harness.inCloud(id) == world(seed: 2))
    #expect(await sync.pendingUploads.isEmpty)
}

@Test("A town that isn't being played waits for the next launch")
@MainActor
func aTownNotInPlayWaits() async throws {
    let harness = Harness()
    let playing = try await playedElsewhere(harness)
    let (sync, id) = (playing.sync, playing.id)

    try await harness.saved(id, 3, sync)

    #expect(try harness.allTowns() == [id: world(seed: 3)])
    #expect(await sync.pendingUploads == [id])
}

@Test("A conflict found before the town is played moves it at its next save")
@MainActor
func aKnownConflictMovesOncePlayed() async throws {
    let harness = Harness()
    let playing = try await playedElsewhere(harness)
    let (sync, play, id) = (playing.sync, playing.play, playing.id)
    try await harness.saved(id, 3, sync)

    play.town = id
    try await harness.saved(id, 4, sync)

    let copy = try #require(play.town)
    #expect(try harness.allTowns() == [id: world(seed: 2), copy: world(seed: 4)])
}

@Test("A download that fails after the move still ends with two towns", arguments: 2 ... 3)
@MainActor
func aFailedDownloadAfterTheMoveEndsWithTwoTowns(changesBeforeStopping: Int) async throws {
    let harness = Harness()
    // The copy and its details are written, the download is not.
    let playing = try await playedElsewhere(harness, writingWith: StoppingWriter(after: changesBeforeStopping))
    let (sync, play, id) = (playing.sync, playing.play, playing.id)
    play.town = id
    try await harness.saved(id, 3, sync)
    let copy = try #require(play.town)
    #expect(try harness.allTowns() == [id: world(seed: 3), copy: world(seed: 3)])
    // Play goes on in the copy before the app is opened again.
    try harness.store.save(world(seed: 4), gameID: copy)

    let relaunched = harness.launchSync()
    let result = await relaunched.launch()
    await relaunched.settle()

    #expect(result.keptTwice == [KeptTown(original: id, copy: copy)])
    #expect(try harness.allTowns() == [id: world(seed: 2), copy: world(seed: 4)])
}

@Test("A town kept twice is reported at each launch until it is seen")
@MainActor
func keptTownsAreReportedUntilSeen() async throws {
    let harness = Harness()
    let playing = try await playedElsewhere(harness)
    let (sync, play, id) = (playing.sync, playing.play, playing.id)
    play.town = id
    try await harness.saved(id, 3, sync)
    let kept = try KeptTown(original: id, copy: #require(play.town))

    #expect(await harness.launchSync().launch().keptTwice == [kept])
    #expect(await harness.launchSync().launch().keptTwice == [kept])
    await harness.launchSync().keptTownsSeen([kept])
    #expect(await harness.launchSync().launch().keptTwice.isEmpty)
}

@Test("A deleted town is no longer reported as kept twice")
@MainActor
func aDeletedTownIsNotReported() async throws {
    let harness = Harness()
    let playing = try await playedElsewhere(harness)
    let (sync, play, id) = (playing.sync, playing.play, playing.id)
    play.town = id
    try await harness.saved(id, 3, sync)

    try harness.store.delete(gameID: #require(play.town))

    #expect(await harness.launchSync().launch().keptTwice.isEmpty)
}
