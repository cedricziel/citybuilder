import CityRender2D
import Foundation
import Testing
@testable import CityCore
@testable import CityPersistence
@testable import CityShell
@testable import CityUI

/// A disk that notes every file the store writes or removes.
private final class RecordingWriter: FileWriter, @unchecked Sendable {
    private let disk = AtomicDiskWriter()
    private let lock = NSLock()
    private var changed: [String] = []

    var changes: [String] {
        lock.withLock { changed }
    }

    func write(_ data: Data, to url: URL) throws {
        lock.withLock { changed.append("write \(url.lastPathComponent)") }
        try disk.write(data, to: url)
    }

    func remove(at url: URL) throws {
        lock.withLock { changed.append("remove \(url.lastPathComponent)") }
        try disk.remove(at: url)
    }

    func read(from url: URL) throws -> Data {
        try disk.read(from: url)
    }

    func exists(at url: URL) -> Bool {
        disk.exists(at: url)
    }
}

/// Every file under `directory`, by its path from there.
private func files(in directory: URL) throws -> [String: Data] {
    var files: [String: Data] = [:]
    for path in try FileManager.default.subpathsOfDirectory(atPath: directory.path) {
        let url = directory.appendingPathComponent(path)
        guard try url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else { continue }
        files[path] = try Data(contentsOf: url)
    }
    return files
}

/// What `now` holds differently from `before`, to name in a failure.
private func differences(_ now: [String: Data], from before: [String: Data]) -> [String] {
    Set(now.keys).union(before.keys).sorted().compactMap { path in
        if before[path] == nil { return "new \(path)" }
        if now[path] == nil { return "gone \(path)" }
        return now[path] == before[path] ? nil : "changed \(path)"
    }
}

@MainActor
private func play(_ session: GameSession, ticks: Int) {
    for _ in 0 ..< ticks {
        session.step()
    }
}

@MainActor
@Suite("Test town")
struct TestTownTests {
    private let directory = FileManager.default.temporaryDirectory.appendingPathComponent("test-town-\(UUID().uuidString)")

    @Test("scenario: Opening, playing and leaving the test town writes nothing")
    func writesNothing() async throws {
        let writer = RecordingWriter()
        let store = SaveStore(baseDirectory: directory, writer: writer)
        let hub = AutosaveHub(store: store, terminationNotification: nil)
        let title = TitleScreenViewModel(
            saveStore: hub.titleStore, sessionFactory: hub.sessionFactory { GameSession(world: $0) }
        )
        title.testTown = hub.testTown
        // Two towns of the player's own, so both Continue and Your Towns have something to lose.
        for seed: UInt64 in [1, 2] {
            title.commit(world: World.newGame(layout: .singleIsland, seed: seed), isNewGame: true)
            try play(#require(title.committedSession), ticks: 5)
            title.returnToTitle()
        }
        // Their checkpoints are copied off this thread: let those land first.
        store.finishUpkeep()
        let changes = writer.changes
        let saved = try files(in: directory)
        let continued = title.mostRecentSave
        let towns = try hub.titleStore.listSaves()
        #expect(towns.count == 2)

        await title.checkTestTown()
        title.openTestTown()
        let session = try #require(title.committedSession)
        #expect(session.world.layout == .archipelago)
        #expect(session.isScratch)
        #expect(session.campaignProgress == nil)

        // Past a season change, which asks for an autosave, then into the background.
        play(session, ticks: Int(CalendarState.ticksPerSeason) + 1)
        hub.appLeftForeground()
        let config = hub.pauseMenu(.iOS, for: session)
        // Leaving from a chapter card or the goals sheet goes through Save Game.
        try config.onSaveGame()
        let menu = PauseMenuViewModel(
            session: session, platform: .iOS, onSaveGame: config.onSaveGame, onSettings: {},
            onQuitToTitle: { title.returnToTitle() }, onQuit: nil
        )
        #expect(!menu.actions.map(\.kind).contains(.saveGame))
        menu.invoke(.quitToTitle)
        title.titleAppeared()
        hub.appLeftForeground()

        // Whatever the test town had queued is written by now, so it would show.
        store.finishUpkeep()
        #expect(title.committedSession == nil)
        #expect(writer.changes == changes, "also: \(writer.changes.dropFirst(changes.count))")
        let left = try files(in: directory)
        #expect(left == saved, "\(differences(left, from: saved))")
        #expect(title.mostRecentSave == continued)
        #expect(try hub.titleStore.listSaves() == towns)
        #expect(title.offersSavedTowns)
    }

    @Test(
        "scenario: The test town opens on its buildings",
        arguments: [CGSize(width: 402, height: 874), CGSize(width: 375, height: 667)] // iPhone 17 and SE
    )
    func opensOnItsBuildings(screen: CGSize) async throws {
        let hub = AutosaveHub(store: SaveStore(baseDirectory: directory), terminationNotification: nil)
        let title = TitleScreenViewModel(
            saveStore: hub.titleStore, sessionFactory: hub.sessionFactory { GameSession(world: $0) }
        )
        title.testTown = hub.testTown
        await title.checkTestTown()
        title.openTestTown()
        let session = try #require(title.committedSession)
        play(session, ticks: 1)

        let camera = session.world.camera
        let centre = IsoMath.screenPoint(forTileFractionalX: camera.centerX, fractionalY: camera.centerY)
        let built = session.world.buildings.values.filter { $0.owner == .player && $0.kind != .road }
        // Clear of the top row and the build controls, 100 points each.
        let inView = built.count { building in
            let point = IsoMath.screenPoint(forTile: building.anchor)
            return abs(point.x - centre.x) * camera.zoom <= screen.width / 2
                && abs(point.y - centre.y) * camera.zoom <= screen.height / 2 - 100
        }
        // Half: the reading then times the town being drawn, not the forest around it.
        #expect(inView * 2 >= built.count, "\(inView) of \(built.count) in view")
        #expect(session.firstStepsGuide == nil)
    }

    @Test("a town started after the test town saves as usual")
    func nextTownSaves() async throws {
        let store = SaveStore(baseDirectory: directory)
        let hub = AutosaveHub(store: store, terminationNotification: nil)
        let title = TitleScreenViewModel(
            saveStore: hub.titleStore, sessionFactory: hub.sessionFactory { GameSession(world: $0) }
        )
        title.testTown = hub.testTown
        await title.checkTestTown()
        title.openTestTown()
        title.returnToTitle()

        title.commit(world: World.newGame(layout: .singleIsland, seed: 3), isNewGame: true)
        let session = try #require(title.committedSession)
        play(session, ticks: 5)
        hub.appLeftForeground()

        #expect(!session.isScratch)
        #expect(store.exists(gameID: session.gameID))
    }

    @Test("scenario: The test town is a big archipelago town")
    func bundledTown() throws {
        let file = try Data(contentsOf: #require(TestTown.file))
        #expect(file.count < 1_000_000)

        let world = try TestTown.load(decodingWith: SaveStore(baseDirectory: directory))
        let built = world.buildings.values.filter { $0.owner == .player && $0.kind != .road }
        #expect(world.layout == .archipelago)
        #expect(built.count >= 100)
        #expect(!world.rivals.isEmpty)
        #expect(world.date.year - world.age.startYear >= 4)
        #expect(!world.isBankrupt)
        // A sandbox: opening it can't win or record anything.
        #expect(world.goals.isEmpty)
        #expect(world.chapterRules.chapterID == nil)
    }

    @Test("scenario: The test town is offered in Debug and TestFlight builds only")
    func offering() {
        #expect(TestTown.isTestBuild(.sandbox))
        #expect(!TestTown.isTestBuild(.production))
        // The App Store can't be asked, as when offline.
        #expect(!TestTown.isTestBuild(nil))
    }
}
