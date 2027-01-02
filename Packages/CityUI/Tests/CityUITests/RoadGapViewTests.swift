import CoreGraphics
import Foundation
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// The card's "Show me" and the gap view. Spec: `platform-shells` / The road
// notice shows the gap, The gap view builds the missing road, The gap view
// says when it cannot build, The gap view is seen over everything.

/// Read at each tap: a date fixed once would fall before the bar's swap in a loaded test run.
private var later: Date {
    Date().addingTimeInterval(1)
}

// MARK: - The card

@MainActor
@Test("scenario: the card leads to the gap")
func theCardLeadsToTheGap() {
    let session = session(inspecting: worldWithAGap())
    #expect(session.offersRoadGap(on: session.inspector))
    session.showRoadGap()
    #expect(session.selectedTile == nil)
    #expect(session.pendingRoadGap?.gap.tiles == gapTiles)
    #expect(session.showsPendingBar)
    #expect(session.allowsCameraPan)
}

@MainActor
@Test(
    "scenario: every building with a road problem has the button",
    arguments: [BuildingKind.warehouse, .house, .fireWatch, .port, .sawmill], [BuildingState.operational, .constructing]
)
func everyBuildingWithoutARoadHasTheButton(kind: BuildingKind, state: BuildingState) {
    var world = roadGapWorld()
    inject(.townCenter, 12, 7, in: &world)
    layRoads(12 ... 14, y: 10, in: &world)
    inject(kind, 4, 8, in: &world, state: state)
    world.tick()
    let session = session(inspecting: world)
    #expect(session.offersRoadGap(on: session.inspector))
}

@MainActor
@Test("scenario: a port cut off from the town has the button")
func aCutOffPortHasTheButton() {
    var world = roadGapWorld()
    inject(.townCenter, 12, 7, in: &world)
    layRoads(12 ... 14, y: 10, in: &world)
    inject(.port, 4, 8, in: &world)
    layRoads(4 ... 6, y: 10, in: &world)
    world.tick()
    let session = session(inspecting: world, at: at(x: 4, y: 8))
    #expect(session.inspector.problem != nil)
    #expect(session.offersRoadGap(on: session.inspector))
}

@MainActor
@Test("scenario: nothing to link to")
func nothingToLinkTo() {
    var world = roadGapWorld()
    inject(.port, 4, 8, in: &world)
    world.tick()
    let session = session(inspecting: world, at: at(x: 4, y: 8))
    #expect(session.inspector.problem == GameText.string("problem.noRoad"))
    #expect(!session.offersRoadGap(on: session.inspector))
}

@MainActor
@Test("scenario: other problems have no such button")
func otherProblemsHaveNoButton() {
    var world = worldWithAGap { layRoads(7 ... 11, y: 10, in: &$0) }
    world.tick()
    let session = session(inspecting: world)
    #expect(!session.offersRoadGap(on: session.inspector))
}

@MainActor
@Test("the way is searched when the selection or the roads change, not on every tick or frame")
func searchedOnlyOnChange() {
    let session = session(inspecting: worldWithAGap())
    session.step()
    let searches = session.roadGapSearches
    #expect(searches > 0)
    for _ in 0 ..< 10 {
        session.step()
        _ = session.offersRoadGap(on: session.inspector)
        _ = session.inspector
    }
    session.showRoadGap()
    for _ in 0 ..< 10 {
        session.step()
        _ = session.placementBar
    }
    #expect(session.roadGapSearches == searches)
    session.world.enqueue(.place(.road, at: at(x: 7, y: 10)))
    session.step()
    #expect(session.roadGapSearches == searches + 1)
}

// MARK: - Building it

@MainActor
@Test("a rival's building at work on its own island does not search again")
func rivalsDoNotSearchAgain() {
    var world = worldWithAGap()
    let theirs = inject(.sawmill, 16, 16, in: &world, state: .constructing)
    world.buildings[theirs]?.owner = .rival(1)
    let session = session(inspecting: world)
    session.step()
    let searches = session.roadGapSearches
    session.world.buildings[theirs]?.state = .operational
    session.step()
    #expect(session.roadGapSearches == searches)
}

@MainActor
@Test("scenario: one tap closes the gap")
func oneTapClosesTheGap() {
    let session = gapViewSession()
    #expect(session.placementBar?.name == "5 tiles missing")
    #expect(session.placementBar?.price == "$25")
    #expect(session.placementBar?.note == "to the town center")
    #expect(session.placementBar?.reason == nil)
    #expect(session.placementBar?.spokenSummary == "5 tiles missing to the town center, 25 dollars")
    #expect(session.placementBar?.offersOthers == false)
    let balance = session.world.economy.balance

    session.confirmFromPlacementBar(now: later)
    #expect(session.pendingRoadGap == nil)
    session.step()
    #expect(gapTiles.allSatisfy { session.world.roadGraph.isConnected($0) })
    #expect(session.world.economy.balance == balance - 25)
    #expect(session.visibleUndoPill?.title == "Road built · 5 tiles · $25")
}

@MainActor
@Test("scenario: one undo takes the link back")
func oneUndoTakesTheLinkBack() {
    let session = gapViewSession()
    let balance = session.world.economy.balance
    session.confirmFromPlacementBar(now: later)
    session.step()

    session.undoLastPlacement()
    session.step()
    #expect(gapTiles.allSatisfy { !session.world.roadGraph.isConnected($0) })
    #expect(session.world.economy.balance == balance)
}

@MainActor
@Test("scenario: cancel changes nothing")
func cancelChangesNothing() {
    let session = gapViewSession()
    session.cancelFromPlacementBar(now: later)
    #expect(session.pendingRoadGap == nil)
    #expect(session.world.pendingCommands.isEmpty)
    #expect(session.placementBar == nil)
}

@MainActor
@Test("a tool, a game over or a map tap: only the first two end the view")
func whatEndsTheView() {
    let session = gapViewSession()
    session.handleTap(at: at(x: 2, y: 2))
    session.handleDrag(at: at(x: 2, y: 2))
    #expect(session.pendingRoadGap != nil)
    #expect(session.selectedTile == nil)
    session.selectTool(.place(.road))
    #expect(session.pendingRoadGap == nil)
}

// MARK: - When it cannot build

@MainActor
@Test("scenario: too little money for the gap")
func tooLittleMoney() {
    let session = gapViewSession()
    session.world.economy.balance = 20
    #expect(session.placementBar?.reason == GameText.string("placement.noMoney"))
    #expect(session.placementBar?.canConfirm == false)
    session.confirmFromPlacementBar(now: later)
    #expect(session.pendingRoadGap != nil)
    #expect(session.world.pendingCommands.isEmpty)
    #expect(session.hud.rejectionMessage(at: Date()) == GameText.string("placement.noMoney"))
}

@MainActor
@Test("scenario: water blocks the way")
func waterBlocksTheWay() {
    // Open only far down, so the island stays one and going around is too long.
    let session = gapViewSession(worldWithAGap(height: 50) { world in
        for y in 0 ..< 49 {
            world.terrainGrid[y * world.mapWidth + 9] = .water
        }
        findIslands(in: &world)
    })
    #expect(session.pendingRoadGap?.gap.blocked.isEmpty == false)
    #expect(session.placementBar?.name == "The way is blocked")
    #expect(session.placementBar?.price.isEmpty == true)
    #expect(session.placementBar?.reason == "Can't build on water")
    #expect(session.placementBar?.canConfirm == false)
    session.confirmFromPlacementBar(now: later)
    #expect(session.world.pendingCommands.isEmpty)
    #expect(session.pendingRoadGap != nil)
}

@MainActor
@Test("scenario: a house blocks the way")
func aHouseBlocksTheWay() {
    // A wall two tiles thick, too long to go around, with the house where the road would cross.
    let session = gapViewSession(worldWithAGap(height: 50) { world in
        for y in 0 ..< 49 where y != 10 && y != 11 {
            inject(.fireWatch, 9, y, in: &world)
            inject(.fireWatch, 10, y, in: &world)
        }
        inject(.house, 9, 10, in: &world)
    })
    #expect(session.pendingRoadGap?.gap.blocked.map(\.tile) == [at(x: 9, y: 10), at(x: 10, y: 10)])
    #expect(session.placementBar?.name == "The way is blocked")
    #expect(session.placementBar?.reason == "Already here: House")
    session.confirmFromPlacementBar(now: later)
    #expect(session.world.pendingCommands.isEmpty)
}

@MainActor
@Test("a way over 60 tiles reads as too far, and nothing is built")
func tooFarAway() {
    let session = gapViewSession(worldWithAGap(townCenterAt: 75, width: 80))
    #expect(session.placementBar?.name == "Too far away")
    #expect(session.placementBar?.canConfirm == false)
    session.confirmFromPlacementBar(now: later)
    #expect(session.world.pendingCommands.isEmpty)
}

@MainActor
@Test("scenario: something is built in the way")
func theViewFollowsTheWorld() {
    let session = gapViewSession()
    inject(.house, 9, 10, in: &session.world)
    session.step()
    let tiles = session.pendingRoadGap?.gap.tiles ?? []
    #expect(!tiles.isEmpty && !tiles.contains(at(x: 9, y: 10)))
}

@MainActor
@Test("the view leaves once the gap is closed")
func theViewLeavesOnceClosed() {
    let session = gapViewSession()
    for tile in gapTiles {
        session.world.enqueue(.place(.road, at: tile))
    }
    session.step()
    #expect(session.pendingRoadGap == nil)
}

@MainActor
@Test("planning a route ends the gap view")
func planningARouteEndsTheView() {
    let session = gapViewSession()
    session.beginRouteAuthoring()
    #expect(session.routeAuthoring != nil)
    #expect(session.pendingRoadGap == nil)
}

@MainActor
@Test("after a game over the check builds nothing and the view goes away")
func aGameOverEndsTheView() {
    let session = gapViewSession()
    let haptics = RecordingHaptics()
    session.haptics = haptics
    session.world.economy.gameOver = true
    session.confirmFromPlacementBar(now: later)
    #expect(session.world.pendingCommands.isEmpty)
    #expect(haptics.played.isEmpty)
    #expect(session.pendingRoadGap == nil)
}

@MainActor
@Test("a game over closes an open view at the next step")
func aGameOverClosesTheViewAtTheNextStep() {
    let session = gapViewSession()
    session.world.economy.gameOver = true
    session.step()
    #expect(session.pendingRoadGap == nil)
}

@MainActor
@Test("after a game over the card offers no way")
func noWayAfterAGameOver() {
    let session = session(inspecting: worldWithAGap())
    session.world.economy.gameOver = true
    #expect(!session.offersRoadGap(on: session.inspector))
    session.showRoadGap()
    #expect(session.pendingRoadGap == nil)
}

@MainActor
@Test("a way that changed under the finger is shown anew, with the refusal")
func theWayChangesUnderTheFinger() {
    let session = gapViewSession()
    let haptics = RecordingHaptics()
    session.haptics = haptics
    // Water is not something the search watches for.
    session.world.terrainGrid[10 * session.world.mapWidth + 9] = .water
    session.confirmFromPlacementBar(now: later)
    #expect(session.world.pendingCommands.isEmpty)
    #expect(session.pendingRoadGap?.gap.tiles.contains(at(x: 9, y: 10)) == false)
    #expect(haptics.played == [.refused])
    #expect(session.hud.rejectionMessage(at: Date()) != nil)
}

// MARK: - Texts

@Test("the gap's texts are there in English and German", arguments: [
    ("roadGap.show", "Show me", "Zeig es mir"),
    ("roadGap.to.townCenter", "to the town center", "bis zum Rathaus"),
    ("roadGap.to.warehouse", "to the warehouse", "bis zum Lagerhaus"),
    ("roadGap.to.marketplace", "to the marketplace", "bis zum Marktplatz"),
    ("roadGap.to.port", "to the port", "bis zum Hafen"),
    ("roadGap.to.granary", "to the granary", "bis zum Kornspeicher"),
    ("roadGap.blocked", "The way is blocked", "Der Weg ist versperrt"),
    ("roadGap.tooFar", "Too far away", "Zu weit weg"),
    ("roadGap.build", "Build", "Bauen")
])
func gapTexts(key: String, en: String, de: String) {
    #expect(GameText.string(key, in: .en) == en)
    #expect(GameText.string(key, in: .de) == de)
}

@Test("counted tiles agree in number")
func countedTiles() {
    #expect(GameText.string("roadGap.missing.one", in: .en) == "1 tile missing")
    #expect(GameText.string("roadGap.missing.many", 2, in: .en) == "2 tiles missing")
    #expect(GameText.string("roadGap.missing.one", in: .de) == "1 Feld fehlt")
    #expect(GameText.string("roadGap.missing.many", 2, in: .de) == "2 Felder fehlen")
}

/// The bar as SwiftUI lays it out at the width it has on a 375-point phone.
@MainActor
private func barHeight(title: String, note: String) -> CGFloat {
    let content = PlacementBarContent(
        item: .building(.road), name: title, price: "$300", materials: [], reason: nil, note: note, offersOthers: false
    )
    let view = PlacementBarView(content: content, confirm: {}, cancel: {}, chooseAnother: {}).frame(width: 359)
    return CGFloat(ImageRenderer(content: view).cgImage?.height ?? 0)
}

@MainActor
@Test("the German bar at 375 points keeps its row, and a longer text grows it upwards instead of cutting it")
func theGermanBarWraps() {
    let title = GameText.string("roadGap.missing.many", 60, in: .de)
    let note = GameText.string("roadGap.to.marketplace", in: .de)
    #expect(barHeight(title: title, note: note) == PlacementBarLayout.rowHeight)
    #expect(barHeight(title: title, note: [note, note, note, note].joined(separator: " ")) > PlacementBarLayout.rowHeight)
}

// MARK: - Keys

@MainActor
@Test("Return and Enter build on the Mac, only while the gap view is open")
func returnBuilds() {
    let session = gapViewSession()
    #expect(MacMapInput.confirms("\r", in: session))
    #expect(MacMapInput.confirms("\u{3}", in: session))
    #expect(!MacMapInput.confirms("r", in: session))
    session.cancelPendingPlacement()
    #expect(!MacMapInput.confirms("\r", in: session))
}

@MainActor
@Test("on Apple TV, Menu cancels even from the bar, and a select on the map builds")
func remoteCancelsAndBuilds() {
    var mapper = RemoteInputMapper()
    let cancelled = gapViewSession()
    mapper.focus = .hud
    _ = mapper.back(session: cancelled)
    #expect(cancelled.pendingRoadGap == nil)
    #expect(!cancelled.isPaused)

    let built = gapViewSession()
    built.useAppleTVInput()
    mapper.focus = .map
    _ = mapper.handle(.selectDown, at: 0, session: built)
    _ = mapper.handle(.selectUp, at: 0.1, session: built)
    #expect(built.pendingRoadGap == nil)
    #expect(built.world.pendingCommands.contains(.place(.road, at: gapTiles[0])))
}

// MARK: - The camera

@MainActor
@Test("scenario: the gap clears the bars", arguments: [1.0, 3.0])
func theGapClearsTheBars(zoom: Double) throws {
    let session = gapViewSession()
    session.world.camera = Camera(centerX: 0, centerY: 22, zoom: zoom)
    let size = CGSize(width: 402, height: 874)
    let insets = EdgeInsets(top: 62, leading: 0, bottom: 34, trailing: 0)
    let screen = HUDScreen(size: size, insets: insets, layout: HUDLayout.make(size: size, idiom: .phone))
    session.hud.placementBarHeight = PlacementBarLayout.rowHeight
    session.frameRoadGap(on: screen, showsMinimap: false, animated: false)

    let top = PlacementBarLayout.freeArea(on: screen, showsMinimap: false).minY
    let bar = PlacementBarLayout.frame(on: screen, height: PlacementBarLayout.rowHeight)
    let framed = try #require(session.pendingRoadGap).framedTiles
    #expect(framed.count >= gapTiles.count + 2)
    for tile in framed {
        let point = PlacementHUDLayout.viewPoint(forTile: tile, camera: session.world.camera, viewSize: size)
        #expect(point.y > top && point.y < bar.minY, "\(tile) at \(point)")
        #expect(point.x > 0 && point.x < size.width, "\(tile) at \(point)")
    }
    #expect(session.world.camera.zoom <= zoom)
}

@MainActor
@Test("scenario: a way too wide for the screen is shown from the building's end")
func aWideGapStandsOnTheBuildingsEnd() throws {
    let session = gapViewSession(worldWithAGap(townCenterAt: 60, width: 80))
    let size = CGSize(width: 375, height: 667)
    let insets = EdgeInsets(top: 20, leading: 0, bottom: 0, trailing: 0)
    let screen = HUDScreen(size: size, insets: insets, layout: HUDLayout.make(size: size, idiom: .phone))
    session.hud.placementBarHeight = PlacementBarLayout.rowHeight
    session.frameRoadGap(on: screen, showsMinimap: false, animated: false)

    let tiles = try #require(session.pendingRoadGap).gap.tiles
    #expect(session.world.camera.zoom == Camera.minZoom)
    let start = try PlacementHUDLayout.viewPoint(forTile: #require(tiles.first), camera: session.world.camera, viewSize: size)
    let end = try PlacementHUDLayout.viewPoint(forTile: #require(tiles.last), camera: session.world.camera, viewSize: size)
    let area = PlacementBarLayout.freeArea(on: screen, showsMinimap: false)
    #expect(abs(start.x - area.midX) < 1, "\(start)")
    #expect(start.y > area.minY && start.y < PlacementBarLayout.frame(on: screen, height: PlacementBarLayout.rowHeight).minY)
    #expect(end.x > size.width, "the way fits after all: \(end)")
}
