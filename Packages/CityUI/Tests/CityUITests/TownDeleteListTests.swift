import CityCore
import Foundation
import Testing
@testable import CityUI

// Tasks 5.1 and 5.3 of openspec/changes/safe-town-saves: asking, deleting and
// what the list and the title show afterwards.

private final class Shelf: SaveStoreFacade, @unchecked Sendable {
    var ids: [UUID] = []
    var details: [UUID: TownDetails] = [:]
    var uncached: Set<UUID> = []
    var readings: [UUID: TownReading] = [:]
    var deleteFails = false
    private(set) var deleted: [UUID] = []
    /// Set to hold the next read until it is signalled.
    var gate: DispatchSemaphore?
    private(set) var isReading = false

    /// Newest first: each town added is older than the ones before it.
    @discardableResult
    func add(
        _ name: String = "Saltmere", custom: String? = nil, origin: TownDetails.Origin = .freePlay, created: TimeInterval = 0
    ) -> UUID {
        let id = UUID()
        ids.append(id)
        details[id] = TownDetails(
            name: custom, defaultName: name, origin: origin, created: Date(timeIntervalSinceReferenceDate: created),
            age: .medieval, year: 1206, residents: 96, outcome: .running, goalsMet: 0, goalsTotal: 0
        )
        return id
    }

    func mostRecentSave() throws -> SaveSummary? {
        ids.first.map(summary)
    }

    func listSaves() throws -> [SaveSummary] {
        ids.map(summary)
    }

    private func summary(_ id: UUID) -> SaveSummary {
        let age = ids.firstIndex(of: id) ?? 0
        return SaveSummary(gameID: id, writeDate: Date(timeIntervalSinceReferenceDate: Double(-age)), displayName: "date \(age)")
    }

    func load(gameID _: UUID) throws -> World {
        World.newGame()
    }

    func deleteTown(gameID: UUID) throws {
        if deleteFails { throw CocoaError(.fileWriteNoPermission) }
        deleted.append(gameID)
        ids.removeAll { $0 == gameID }
        details[gameID] = nil
    }

    func cachedDetails(gameID: UUID) -> TownDetails? {
        uncached.contains(gameID) ? nil : details[gameID]
    }

    func storedDetails(gameID: UUID) -> TownDetails? {
        details[gameID]
    }

    func readTown(gameID: UUID) -> TownReading {
        let reading = readings[gameID] ?? details[gameID].map(TownReading.ready) ?? .unreadable(nil)
        isReading = true
        gate?.wait()
        return reading
    }
}

@MainActor
private func opened(_ shelf: Shelf) throws -> (title: TitleScreenViewModel, list: SavedTownsModel) {
    let title = TitleScreenViewModel(saveStore: shelf, sessionFactory: { GameSession(world: $0) })
    title.savedTownsRequested()
    return try (title, #require(title.savedTowns))
}

@MainActor
private func delete(_ list: SavedTownsModel, _ id: UUID) throws {
    try list.startDelete(#require(list.towns.first { $0.id == id }))
    list.commitDelete()
}

@MainActor
@Test("scenario: cancelling keeps the town")
func cancellingKeepsTheTown() throws {
    let shelf = Shelf()
    shelf.add()
    let (_, list) = try opened(shelf)

    list.startDelete(list.towns[0])
    #expect(list.isConfirmingDelete)
    list.isConfirmingDelete = false

    #expect(shelf.deleted.isEmpty)
    #expect(list.towns.count == 1)
}

@MainActor
@Test("the question names the town as its row does")
func questionNamesTheTown() throws {
    let shelf = Shelf()
    shelf.add(custom: "Oberschwarzbach-am-Stein")
    shelf.add(origin: .scenario(.guildTown), created: 20)
    shelf.add(origin: .scenario(.guildTown), created: 10)
    let (_, list) = try opened(shelf)

    for town in list.towns {
        list.startDelete(town)
        #expect(list.deleteName == list.title(of: town))
    }
    #expect(list.towns.map(list.title(of:)) == ["Oberschwarzbach-am-Stein", "The Guild Town 2", "The Guild Town"])
}

@MainActor
@Test("a deletion updates the list and its numbering")
func deletionUpdatesTheNumbering() throws {
    let shelf = Shelf()
    shelf.add(origin: .scenario(.guildTown), created: 20)
    let older = shelf.add(origin: .scenario(.guildTown), created: 10)
    let (_, list) = try opened(shelf)

    try delete(list, older)

    #expect(shelf.deleted == [older])
    #expect(list.towns.map(list.title(of:)) == ["The Guild Town"])
}

@MainActor
@Test("Continue moves on to the next town and goes with the last one")
func continueFollowsADeletion() throws {
    let shelf = Shelf()
    let newest = shelf.add("Saltmere")
    let older = shelf.add("Fennelby")
    let (title, list) = try opened(shelf)

    try delete(list, newest)
    #expect(title.mostRecentSave?.gameID == older)
    #expect(title.continueTown == "Fennelby · 1206")
    #expect(title.savedTowns != nil)

    try delete(list, older)
    #expect(title.mostRecentSave == nil)
    #expect(title.continueTown == nil)
    #expect(!title.offersSavedTowns)
    #expect(title.savedTowns == nil)
}

@MainActor
@Test("a town that could not be deleted stays with its name, and can be tried again")
func failedDeletionKeepsTheRow() throws {
    let shelf = Shelf()
    let id = shelf.add(custom: "Home")
    shelf.deleteFails = true
    let (_, list) = try opened(shelf)

    try delete(list, id)
    #expect(list.deleteFailed)
    #expect(list.deleteName == "Home")
    #expect(list.towns.map(list.title(of:)) == ["Home"])

    shelf.deleteFails = false
    try delete(list, id)
    #expect(list.towns.isEmpty)
}

@MainActor
@Test("a damaged town with nothing known of it can be deleted, a loading one not yet")
func damagedTownCanBeDeleted() async throws {
    let shelf = Shelf()
    let id = shelf.add()
    shelf.uncached = [id]
    shelf.readings[id] = .unreadable(nil)
    let (_, list) = try opened(shelf)
    #expect(!list.canDelete(list.towns[0]))

    await list.loadDetails()
    #expect(list.canDelete(list.towns[0]))
    try delete(list, id)

    #expect(shelf.deleted == [id])
}

@MainActor
@Test("VoiceOver goes to the next row, or to the one before the last")
func focusMovesToANeighbour() throws {
    let shelf = Shelf()
    let first = shelf.add("A")
    let second = shelf.add("B")
    let third = shelf.add("C")
    let (_, list) = try opened(shelf)

    try delete(list, second)
    #expect(list.focusedTown == third)

    try delete(list, third)
    #expect(list.focusedTown == first)
}

@MainActor
@Test("a deletion while the list is still loading leaves the other rows right")
func deletionWhileLoading() async throws {
    let shelf = Shelf()
    let known = shelf.add("Saltmere")
    let second = shelf.add("Fennelby")
    let third = shelf.add("Larkhow")
    shelf.uncached = [second, third]
    let (_, list) = try opened(shelf)
    let gate = DispatchSemaphore(value: 0)
    shelf.gate = gate

    let loading = Task { await list.loadDetails() }
    while !shelf.isReading {
        await Task.yield()
    }
    try delete(list, known)
    gate.signal()
    gate.signal()
    await loading.value

    #expect(list.towns.map(\.id) == [second, third])
    #expect(list.towns.map(\.details?.defaultName) == ["Fennelby", "Larkhow"])
}
