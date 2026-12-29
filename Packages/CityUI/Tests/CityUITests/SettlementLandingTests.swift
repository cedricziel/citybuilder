import Testing
@testable import CityCore
@testable import CityUI

// Spec: `platform-shells` / The landing can be watched, The line leads on after paying.

extension SettlingGame {
    /// Runs the game until `done`, five minutes of it at most.
    func run(until done: () -> Bool) {
        for _ in 0 ..< 3000 where !done() {
            session.step()
        }
    }

    /// Sends the settlers and runs until they are ashore.
    func land() {
        session.world.enqueue(.settleIsland(first))
        session.step()
        run { session.world.settlerVoyage == nil }
    }

    var townCenter: Building? {
        session.world.buildings.values.first {
            $0.kind == .townCenter && session.world.islandID(at: $0.anchor) == first
        }
    }

    func buildTownCenter() {
        run { townCenter?.state != .constructing }
    }

    var note: SailingNote? {
        session.shownNote
    }

    var cameraPoint: [Double] {
        [session.world.camera.centerX, session.world.camera.centerY]
    }

    func look(at island: IslandID) throws {
        let site = try #require(session.world.islandsToSettle.first { $0.islandID == island }?.townCenterSite)
        session.centerCamera(onX: Double(site.x), y: Double(site.y), animated: false)
        session.step()
    }

    /// Puts an operational port of the player's on the settled island.
    @discardableResult
    func buildPort() throws -> EntityID {
        let anchor = try #require(session.world.harbour(on: first))
        return inject(.port, anchor.x, anchor.y, in: &session.world)
    }
}

@MainActor
@Test("scenario: watch")
func scenarioWatch() throws {
    let game = try SettlingGame()
    let before = game.cameraPoint
    game.land()

    let landed = try #require(game.note)
    #expect(landed.title == "Your settlers have landed")
    #expect(landed.text == "They are building a town center on \(game.name).")
    #expect(landed.action == "Watch")
    #expect(landed.dismiss == "Not now")
    #expect(game.cameraPoint == before)
    #expect(game.townCenter?.state == .constructing)

    game.session.acceptNote(animated: false)
    let center = try #require(game.townCenter)
    #expect(game.session.world.islandID(at: center.anchor) == game.first)
    #expect(abs(game.cameraPoint[0] - Double(center.anchor.x)) <= 1.5)
    #expect(abs(game.cameraPoint[1] - Double(center.anchor.y)) <= 1.5)

    // Looking away again does not put the card off.
    game.session.centerCamera(onX: 0, y: 0, animated: false)
    game.buildTownCenter()
    let yours = try #require(game.note)
    #expect(yours.title == "\(game.name) is yours")
    #expect(yours.text == "40 wood and 20 planks are in the new town center. The ship stays with you, too.")
    #expect(yours.action == "Build a port")
    #expect(yours.dismiss == "Later")
}

@MainActor
@Test("scenario: the town goes on")
func scenarioTheTownGoesOn() throws {
    let game = try SettlingGame()
    game.knowsTheBasics()
    game.land()
    let before = game.cameraPoint

    game.session.dismissNote()
    game.buildTownCenter()
    for _ in 0 ..< 50 {
        game.session.step()
    }

    #expect(game.note == nil)
    #expect(game.cameraPoint == before)
    #expect(game.line?.title == "\(game.name): build a port")

    // The card has waited for the player to look.
    try game.look(at: game.first)
    #expect(game.note?.title == "\(game.name) is yours")
}

@MainActor
@Test("the card of an unwatched landing waits for the island to be selected too")
func theCardOfAnUnwatchedLandingWaitsForTheIslandToBeSelectedToo() throws {
    let game = try SettlingGame()
    game.land()
    game.session.dismissNote()
    game.buildTownCenter()
    #expect(game.note == nil)

    game.session.selectedTile = game.townCenter?.anchor
    game.session.step()
    game.session.selectedTile = nil
    game.session.step()
    #expect(game.note?.title == "\(game.name) is yours")
}

@MainActor
@Test("an unanswered landing note can still be watched once the town center stands")
func anUnansweredLandingNoteCanStillBeWatchedOnceTheTownCenterStands() throws {
    let game = try SettlingGame()
    game.land()
    game.buildTownCenter()
    #expect(game.note?.action == "Watch")

    game.session.acceptNote(animated: false)
    game.session.step()
    #expect(game.note?.title == "\(game.name) is yours")
}

@MainActor
@Test("the voyage's card makes way for the landing note")
func theVoyagesCardMakesWayForTheLandingNote() throws {
    let game = try SettlingGame()
    game.session.world.enqueue(.settleIsland(game.first))
    game.session.step()
    try game.tap(game.first)
    #expect(game.voyage != nil)

    game.run { game.session.world.settlerVoyage == nil }
    #expect(game.session.selectedTile == nil)
    #expect(game.note?.title == "Your settlers have landed")
}

@MainActor
@Test("build a port opens the tray over a free plot")
func buildAPortOpensTheTrayOverAFreePlot() throws {
    let game = try SettlingGame()
    game.land()
    game.session.acceptNote(animated: false)
    game.buildTownCenter()
    let site = try #require(game.session.world.harbour(on: game.first))

    game.session.acceptNote(animated: false)

    #expect(game.session.buildRail.openDrawer == BuildCategory.of(.port))
    #expect(game.session.selectedTile == nil)
    #expect(game.cameraPoint == [Double(site.x), Double(site.y)])
}

@MainActor
@Test("with a port already there the card shows it instead")
func withAPortAlreadyThereTheCardShowsItInstead() throws {
    let game = try SettlingGame()
    game.land()
    game.session.acceptNote(animated: false)
    let port = try game.buildPort()
    game.buildTownCenter()
    #expect(game.note?.action == "Show me")

    game.session.acceptNote(animated: false)

    #expect(game.session.selectedTile == game.session.world.buildings[port]?.anchor)
}

@MainActor
@Test("loading a game tells none of the landing again")
func loadingAGameTellsNoneOfTheLandingAgain() throws {
    let game = try SettlingGame()
    game.land()

    let loaded = GameSession(world: game.session.world)
    for _ in 0 ..< 200 {
        loaded.step()
    }

    #expect(loaded.shownNote == nil)
}

@MainActor
@Test("the landing notes speak German")
func theLandingNotesSpeakGerman() throws {
    try Language.$scoped.withValue(.de) {
        let game = try SettlingGame()
        game.knowsTheBasics()
        game.land()
        #expect(game.note?.title == "Deine Siedler sind gelandet")
        #expect(game.note?.text == "Sie bauen auf \(game.name) ein Rathaus.")
        #expect(game.note?.action == "Ansehen")
        #expect(game.note?.dismiss == "Nicht jetzt")
        game.session.acceptNote(animated: false)
        game.buildTownCenter()
        #expect(game.note?.title == "\(game.name) gehört dir")
        #expect(game.note?.text == "Im neuen Rathaus liegen 40 Holz und 20 Bretter. Auch das Schiff bleibt bei dir.")
        #expect(game.note?.action == "Hafen bauen")
        #expect(game.note?.dismiss == "Später")
        game.session.dismissNote()

        #expect(game.line?.title == "\(game.name): Baue einen Hafen")
        #expect(game.line?.detail == "Dann holen Schiffe das Holz heim")
        try game.buildPort()
        game.session.refreshNextGoal()
        #expect(game.line?.title == "Hol das Holz heim")
        #expect(game.line?.detail == "Tippe auf den Hafen von \(game.name)")
    }
}
