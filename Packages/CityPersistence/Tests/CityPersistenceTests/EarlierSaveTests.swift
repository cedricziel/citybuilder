import Foundation
import os
import Testing
@testable import CityCore
@testable import CityPersistence

// Tasks 6.1 to 6.4 of openspec/changes/safe-town-saves: what is kept of a
// town's past, and opening it again.

/// Real files. Removing can be made to fail, copying too, and the disk can be
/// made to run full.
private final class TroubledWriter: FileWriter {
    struct Trouble {
        var removing = false
        var copying = false
        /// Writes outside `earlier` fail while it holds more files than this.
        var roomForEarlier: Int?
        /// Writes of a town's details fail.
        var detailsDoNotFit = false
    }

    let trouble = OSAllocatedUnfairLock(initialState: Trouble())
    private let disk = AtomicDiskWriter()

    func write(_ data: Data, to url: URL) throws {
        if let room = trouble.withLock({ $0.roomForEarlier }), !url.path.contains("/earlier/") {
            let saves = url.path.contains("/info/") ? url.deletingLastPathComponent().deletingLastPathComponent()
                : url.deletingLastPathComponent()
            if earlierFiles(below: saves) > room { throw CocoaError(.fileWriteOutOfSpace) }
        }
        if trouble.withLock({ $0.detailsDoNotFit }), url.path.contains("/info/") { throw CocoaError(.fileWriteOutOfSpace) }
        try disk.write(data, to: url)
    }

    private func earlierFiles(below saves: URL) -> Int {
        let paths = (try? FileManager.default.subpathsOfDirectory(atPath: saves.appendingPathComponent("earlier").path)) ?? []
        return paths.count { $0.hasSuffix(".json") }
    }

    func read(from url: URL) throws -> Data {
        try disk.read(from: url)
    }

    func remove(at url: URL) throws {
        if trouble.withLock({ $0.removing }) { throw CocoaError(.fileWriteNoPermission) }
        try disk.remove(at: url)
    }

    func exists(at url: URL) -> Bool {
        disk.exists(at: url)
    }

    func copy(_ url: URL, to copy: URL) throws {
        if trouble.withLock({ $0.copying }) { throw CocoaError(.fileWriteOutOfSpace) }
        try disk.copy(url, to: copy)
    }
}

private func tempStore(writer: FileWriter = AtomicDiskWriter()) -> SaveStore {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("earlier-\(UUID().uuidString)")
    return SaveStore(baseDirectory: folder, writer: writer)
}

private func town(atTick ticks: Int) -> World {
    var world = World.newGame()
    for _ in 0 ..< ticks {
        _ = world.tick()
    }
    return world
}

private func lost(atTick ticks: Int) -> World {
    var world = town(atTick: ticks)
    world.scenarioLoss = .bankruptcy
    return world
}

private let firstSave = Date(timeIntervalSince1970: 1_700_000_000)

private func minute(_ minutes: Int) -> Date {
    firstSave.addingTimeInterval(TimeInterval(minutes * 60))
}

/// Minutes after the first save at which the kept states of `kind` were written.
private func kept(_ kind: EarlierSave.Kind, of gameID: UUID, in store: SaveStore) -> [Int] {
    store.finishUpkeep()
    return store.earlierSaves(gameID: gameID)
        .filter { $0.kind == kind }
        .compactMap(\.writtenAt)
        .map { Int($0.timeIntervalSince(firstSave) / 60) }
}

/// Saves every two minutes from `first` to `last`.
private func play(_ gameID: UUID, in store: SaveStore, from first: Int = 0, to last: Int) throws {
    for minutes in stride(from: first, through: last, by: 2) {
        try store.autosave(town(atTick: 1 + minutes), gameID: gameID, at: minute(minutes))
        store.finishUpkeep()
    }
}

@Test("scenario: checkpoints are spaced and limited")
func checkpointsAreSpacedAndLimited() throws {
    let store = tempStore()
    let gameID = store.newTownID()

    try play(gameID, in: store, to: 60)

    #expect(kept(.checkpoint, of: gameID, in: store) == [60, 50, 40])
    #expect(try store.listSaves().map(\.gameID) == [gameID])
}

@Test("scenario: losing keeps the saves from before")
func losingKeepsTheSavesFromBefore() throws {
    let store = tempStore()
    let gameID = store.newTownID()
    try play(gameID, in: store, to: 24)

    for minutes in [40, 60, 80] {
        try store.save(lost(atTick: minutes), gameID: gameID, at: minute(minutes))
        store.finishUpkeep()
    }

    #expect(kept(.checkpoint, of: gameID, in: store) == [20, 10, 0])
}

@Test("scenario: the start of the session is kept")
func startOfTheSessionIsKept() throws {
    let store = tempStore()
    let gameID = store.newTownID()
    try store.save(town(atTick: 3), gameID: gameID, at: minute(0))

    try store.keepSessionStart(gameID: gameID, loaded: store.loadReportingSource(gameID: gameID))
    try play(gameID, in: store, from: 5, to: 125)

    #expect(kept(.sessionStart, of: gameID, in: store) == [0])
    try store.keepSessionStart(gameID: gameID, loaded: store.loadReportingSource(gameID: gameID))
    #expect(kept(.sessionStart, of: gameID, in: store) == [125])
}

@Test("a town opened from its backup starts its session there, and a lost town keeps the older start")
func sessionStartFollowsWhatWasLoaded() throws {
    let store = tempStore()
    let gameID = store.newTownID()
    try store.save(town(atTick: 1), gameID: gameID, at: minute(0))
    try store.save(town(atTick: 2), gameID: gameID, at: minute(1))
    try Data("damaged".utf8).write(to: store.url(for: gameID))

    try store.keepSessionStart(gameID: gameID, loaded: store.loadReportingSource(gameID: gameID))
    #expect(kept(.sessionStart, of: gameID, in: store) == [0])

    try store.save(lost(atTick: 9), gameID: gameID, at: minute(2))
    try store.keepSessionStart(gameID: gameID, loaded: store.loadReportingSource(gameID: gameID))
    #expect(kept(.sessionStart, of: gameID, in: store) == [0])
}

@Test("scenario: a damaged save never replaces the backup", arguments: [true, false])
func backupIsOnlyEverAGoodSave(byHand: Bool) throws {
    let store = tempStore()
    let gameID = store.newTownID()
    func write(_ tick: Int) throws {
        let world = town(atTick: tick)
        _ = try byHand ? store.save(world, gameID: gameID) : store.autosave(world, gameID: gameID)
    }
    try write(1)
    try write(2)
    #expect(try store.decode(Data(contentsOf: store.backupURL(for: gameID))).tickCount == 1)

    try Data("damaged".utf8).write(to: store.url(for: gameID))
    try write(3)

    #expect(try store.decode(Data(contentsOf: store.backupURL(for: gameID))).tickCount == 1)
    #expect(try Data(contentsOf: store.damagedURL(for: gameID)) == Data("damaged".utf8))
}

@Test("a checkpoint that cannot be written never fails the save")
func failedCheckpointDoesNotFailTheSave() throws {
    let writer = TroubledWriter()
    writer.trouble.withLock { $0.copying = true }
    let store = tempStore(writer: writer)
    let gameID = store.newTownID()

    #expect(try store.save(town(atTick: 4), gameID: gameID))

    #expect(try store.load(gameID: gameID).tickCount == 4)
    #expect(kept(.checkpoint, of: gameID, in: store).isEmpty)
}

@Test("an interrupted prune is repaired by the next save")
func interruptedPruneIsRepaired() throws {
    let writer = TroubledWriter()
    let store = tempStore(writer: writer)
    let gameID = store.newTownID()
    writer.trouble.withLock { $0.removing = true }
    try play(gameID, in: store, to: 40)
    #expect(kept(.checkpoint, of: gameID, in: store).count == 5)

    writer.trouble.withLock { $0.removing = false }
    try store.save(town(atTick: 99), gameID: gameID, at: minute(41))

    #expect(kept(.checkpoint, of: gameID, in: store) == [40, 30, 20])
}

@Test("scenario: a full disk keeps the current save")
func currentSaveWinsOnAFullDisk() throws {
    let writer = TroubledWriter()
    let store = tempStore(writer: writer)
    let gameID = store.newTownID()
    try play(gameID, in: store, to: 20)
    writer.trouble.withLock { $0.roomForEarlier = 1 }

    #expect(try store.save(town(atTick: 50), gameID: gameID, at: minute(21)))

    #expect(try store.load(gameID: gameID).tickCount == 50)
    #expect(kept(.checkpoint, of: gameID, in: store) == [20])
}

@Test("scenario: a full disk never takes a town's last readable copy", arguments: [false, true])
func fullDiskSparesTheLastReadableCopy(newestIsDamaged: Bool) throws {
    let writer = TroubledWriter()
    let store = tempStore(writer: writer)
    let broken = store.newTownID()
    let other = store.newTownID()
    try play(broken, in: store, to: 20)
    let newest = try #require(store.earlierFiles(of: broken).first { $0.lastPathComponent.hasPrefix("3-") })
    for url in [store.url(for: broken), store.backupURL(for: broken)] + (newestIsDamaged ? [newest] : []) {
        try Data("damaged".utf8).write(to: url)
    }
    let last = [newestIsDamaged ? 10 : 20]
    writer.trouble.withLock { $0.roomForEarlier = 1 }

    #expect(try store.save(town(atTick: 50), gameID: other, at: minute(21)))
    #expect(kept(.checkpoint, of: broken, in: store) == last)

    writer.trouble.withLock { $0.roomForEarlier = 0 }
    #expect(throws: SaveError.self) { try store.save(town(atTick: 51), gameID: other, at: minute(22)) }
    #expect(kept(.checkpoint, of: broken, in: store) == last)
}

@Test("scenario: opening on a full disk costs nothing", arguments: [false, true])
func openingOnAFullDiskCostsNothing(onlyTheDetailsDoNotFit: Bool) throws {
    let writer = TroubledWriter()
    let store = tempStore(writer: writer)
    let gameID = store.newTownID()
    let other = store.newTownID()
    try play(gameID, in: store, to: 20)
    try play(other, in: store, to: 20)
    let checkpoint = try #require(store.earlierSaves(gameID: gameID).first { $0.kind == .checkpoint })
    let files = { try Set(FileManager.default.subpathsOfDirectory(atPath: store.baseDirectory.path)) }
    let before = try files()
    writer.trouble.withLock { trouble in
        if onlyTheDetailsDoNotFit {
            trouble.detailsDoNotFit = true
        } else {
            trouble.roomForEarlier = 0
        }
    }

    #expect(throws: SaveError.self) {
        try store.openAsNewTown(from: checkpoint.file, of: gameID, named: "Saltmere (earlier)")
    }

    #expect(try files() == before)
    #expect(try Set(store.listSaves().map(\.gameID)) == [gameID, other])
}

@Test("a town's current state is reported only while its save opens")
func currentStateNeedsAReadableSave() throws {
    let store = tempStore()
    let gameID = store.newTownID()
    try store.save(town(atTick: 3), gameID: gameID, at: minute(4))

    let now = try #require(store.currentState(gameID: gameID))
    #expect(now.kind == .current)
    #expect(now.writtenAt == minute(4))

    try Data("damaged".utf8).write(to: store.url(for: gameID))
    #expect(store.currentState(gameID: gameID) == nil)
}

@Test("scenario: going back keeps the current town")
func goingBackKeepsTheCurrentTown() throws {
    let store = tempStore()
    let gameID = store.newTownID()
    store.noteScenario("guild-town", for: gameID)
    try store.autosave(town(atTick: 5), gameID: gameID, at: minute(0))
    try store.autosave(town(atTick: 9), gameID: gameID, at: minute(2))
    store.finishUpkeep()
    let checkpoint = try #require(store.earlierSaves(gameID: gameID).first { $0.kind == .checkpoint })
    let save = try Data(contentsOf: store.url(for: gameID))

    let copy = try store.openAsNewTown(from: checkpoint.file, of: gameID, named: "Saltmere (earlier)")

    #expect(try Data(contentsOf: store.url(for: gameID)) == save)
    #expect(try store.load(gameID: copy).tickCount == 5)
    #expect(try Set(store.listSaves().map(\.gameID)) == [gameID, copy])
    #expect(try store.listSaves().first?.gameID == copy)
    #expect(store.storedInfo(gameID: copy)?.name == "Saltmere (earlier)")
    #expect(store.storedInfo(gameID: copy)?.origin == .scenario("guild-town"))
}
