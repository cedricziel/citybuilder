import Foundation
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// Spec `platform-shells`: the placement bar and the tool strip name a missing road, the gap view
// opens after placing, and an idle building speaks up (`offer-the-road-while-building`).

/// The town center's road starts at x 12 on row 10, so a farm here is 3 tiles from it.
private let away = at(x: 7, y: 9)
private let beside = at(x: 10, y: 9)
private let elsewhere = at(x: 3, y: 3)

private let noRoad = "No road here yet. It won't work without one."
private let cutOff = "This road doesn't reach the town center."
private let next = "Next: its road"

private func town(balance: Int64 = 1000, stocked: Bool = true) -> World {
    var world = roadGapWorld()
    world.economy.balance = balance
    let center = inject(.townCenter, 12, 7, in: &world)
    if stocked {
        world.stockpiles[center]?.deposit(.wood, amount: 24)
        world.stockpiles[center]?.deposit(.planks, amount: 24)
    }
    layRoads(12 ... 14, y: 10, in: &world)
    return world
}

@MainActor
private func phone(_ world: World = town()) -> GameSession {
    let session = GameSession(world: world)
    session.showsPhonePanels = true
    session.undoIdiom = .phone
    session.confirmsBuildingPlacement = true
    session.hideFirstSteps()
    return session
}

@MainActor
private func wide(_ world: World = town()) -> GameSession {
    let session = GameSession(world: world)
    session.confirmsBuildingPlacement = true
    session.hideFirstSteps()
    return session
}

@MainActor
private func pending(_ kind: BuildingKind, at tile: TileCoordinate, in session: GameSession) {
    session.selectTool(.place(kind))
    session.beginPendingPlacement(kind: kind, at: tile)
}

/// Places a building from the bar and runs the tick that puts it on the map.
@MainActor
private func place(_ kind: BuildingKind, at tile: TileCoordinate, in session: GameSession) {
    if session.selectedTool != .place(kind) { session.selectTool(.place(kind)) }
    session.beginPendingPlacement(kind: kind, at: tile)
    session.confirmPendingPlacement()
    session.step()
}

@MainActor
private func run(_ session: GameSession, ticks: Int) {
    for _ in 0 ..< ticks {
        session.step()
    }
}

@MainActor
private func roads(_ session: GameSession) -> Int {
    session.world.buildings.values.count { $0.kind == .road }
}

// MARK: - The line in the bar

@MainActor
@Test("scenario: a farm away from the road")
func aFarmAwayFromTheRoad() {
    let session = phone()
    pending(.farm, at: away, in: session)
    #expect(session.placementBar?.roadLine == noRoad)
    #expect(session.placementBar?.canConfirm == true)
    #expect(session.placementBar?.spokenSummary.hasSuffix(noRoad) == true)
}

@MainActor
@Test("scenario: the line goes beside a joined road")
func theLineGoesBesideAJoinedRoad() {
    let session = phone()
    pending(.farm, at: away, in: session)
    session.movePendingPlacement(to: beside)
    #expect(session.placementBar != nil)
    #expect(session.placementBar?.roadLine == nil)
}

@MainActor
@Test("scenario: a road that leads nowhere")
func aRoadThatLeadsNowhere() {
    var world = town()
    layRoads(4 ... 5, y: 14, in: &world)
    let session = phone(world)
    pending(.sawmill, at: at(x: 4, y: 12), in: session)
    #expect(session.placementBar?.roadLine == cutOff)
}

@MainActor
@Test("scenario: a forester needs no road")
func aForesterNeedsNoRoad() {
    let session = phone()
    pending(.forester, at: elsewhere, in: session)
    #expect(session.placementBar != nil)
    #expect(session.placementBar?.roadLine == nil)
}

@MainActor
@Test("scenario: road and materials are both missing")
func roadAndMaterialsAreBothMissing() {
    var world = town(stocked: false)
    // A producer of wood, so the farm may wait for it.
    inject(.lumberjackHut, 20, 20, in: &world)
    let session = phone(world)
    pending(.farm, at: away, in: session)
    #expect(session.placementBar?.roadLine == noRoad)
    #expect(session.placementBar?.waitLine != nil)
}

@MainActor
@Test("a refusal hides the road line")
func aRefusalHidesTheRoadLine() {
    let session = phone()
    pending(.farm, at: at(x: 12, y: 7), in: session)
    #expect(session.placementBar?.reason != nil)
    #expect(session.placementBar?.roadLine == nil)
}

@MainActor
@Test("scenario: dragging a building searches no way")
func draggingSearchesNoWay() {
    let session = phone()
    pending(.house, at: at(x: 2, y: 2), in: session)
    _ = session.placementBar
    let searches = session.roadGapSearches
    for step in 0 ..< 40 {
        session.movePendingPlacement(to: at(x: 2 + step % 8, y: 2 + step / 8 * 2))
        _ = session.placementBar
    }
    #expect(session.roadGapSearches == searches)
}

@MainActor
@Test("scenario: standing still asks once")
func standingStillAsksOnce() {
    let session = phone()
    pending(.house, at: elsewhere, in: session)
    for _ in 0 ..< 100 {
        session.step()
        _ = session.placementBar
    }
    #expect(session.roadAccessAsks == 1)
}

// MARK: - The gap view after placing

@MainActor
@Test("scenario: the road follows the farm")
func theRoadFollowsTheFarm() {
    let session = phone()
    place(.farm, at: away, in: session)
    #expect(session.pendingRoadGap?.isOffered == true)
    #expect(session.placementBar?.nextLine == next)
    #expect(session.placementBar?.name == "3 tiles missing")
    #expect(session.placementBar?.price == "$15")
    #expect(session.placementBar?.spokenSummary.hasPrefix(next) == true)
    let before = roads(session)
    session.confirmPendingPlacement()
    session.step()
    #expect(roads(session) == before + 3)
}

@MainActor
@Test("scenario: the road can be refused")
func theRoadCanBeRefused() throws {
    let session = phone()
    try session.buildRail.showTray(at: #require(BuildCategory.of(.farm)), in: session)
    let before = roads(session)
    place(.farm, at: away, in: session)
    #expect(session.pendingRoadGap != nil)
    session.cancelPendingPlacement()
    session.step()
    #expect(session.pendingRoadGap == nil)
    #expect(session.world.occupiedTiles[away] != nil)
    #expect(roads(session) == before)
    #expect(session.buildRail.openDrawer != nil)
    #expect(!session.showsPendingBar)
}

@MainActor
@Test("scenario: placed while paused")
func placedWhilePaused() {
    let session = phone()
    session.isPaused = true
    place(.farm, at: away, in: session)
    #expect(session.pendingRoadGap == nil)
    session.isPaused = false
    #expect(session.pendingRoadGap == nil)
    session.step()
    #expect(session.pendingRoadGap?.isOffered == true)
}

@MainActor
@Test("scenario: no way to offer")
func noMoneyNoOffer() {
    // The farm takes everything.
    let session = phone(town(balance: 60))
    place(.farm, at: away, in: session)
    #expect(session.world.occupiedTiles[away] != nil)
    #expect(session.pendingRoadGap == nil)
}

@MainActor
@Test("a building beside the road gets no offer")
func noOfferBesideTheRoad() {
    let session = phone()
    place(.farm, at: beside, in: session)
    #expect(session.pendingRoadGap == nil)
}

@MainActor
@Test("scenario: wide screens keep placing")
func wideScreensKeepPlacing() {
    let session = wide()
    place(.farm, at: away, in: session)
    #expect(session.pendingRoadGap == nil)
    #expect(session.selectedTool == .place(.farm))
}

@MainActor
@Test("scenario: three houses in a row")
func threeHousesInARow() throws {
    let session = phone()
    try session.buildRail.showTray(at: #require(BuildCategory.of(.house)), in: session)
    session.buildRail.arm(.house, in: session, keepsOpen: true)
    place(.house, at: elsewhere, in: session)
    #expect(session.pendingRoadGap != nil)
    session.cancelPendingPlacement()
    for tile in [at(x: 3, y: 6), at(x: 3, y: 14)] {
        #expect(session.selectedTool == .place(.house))
        session.beginPendingPlacement(kind: .house, at: tile)
        #expect(session.placementBar?.roadLine == noRoad)
        session.confirmPendingPlacement()
        session.step()
        #expect(session.pendingRoadGap == nil)
    }
}

@MainActor
@Test("scenario: a new tray offers again")
func aNewTrayOffersAgain() throws {
    let session = phone()
    let category = try #require(BuildCategory.of(.house))
    session.buildRail.showTray(at: category, in: session)
    place(.house, at: elsewhere, in: session)
    session.cancelPendingPlacement()
    session.buildRail.closeTray(in: session)
    session.buildRail.showTray(at: category, in: session)
    place(.house, at: at(x: 3, y: 14), in: session)
    #expect(session.pendingRoadGap?.isOffered == true)
}

// MARK: - The note card

@MainActor
private func idleSession(_ kinds: [(BuildingKind, TileCoordinate)]) -> GameSession {
    var world = town()
    for (kind, tile) in kinds {
        inject(kind, tile.x, tile.y, in: &world)
    }
    return phone(world)
}

@MainActor
@Test("scenario: a farm left without a road")
func aFarmLeftWithoutARoad() {
    let session = idleSession([(.farm, away)])
    run(session, ticks: 600)
    #expect(session.shownNote == nil)
    session.step()
    #expect(session.shownNote?.title == "Farm stands idle")
    #expect(session.shownNote?.text == "Without a road, its food never reaches the town.")
    #expect(session.shownNote?.action == "Show me")
    #expect(session.shownNote?.hasCross == true)
    session.acceptNote(animated: false)
    #expect(session.shownNote == nil)
    #expect(session.pendingRoadGap?.gap.tiles.count == 3)
    #expect(session.pendingRoadGap?.isOffered == false)
}

@MainActor
@Test("an idle building that is no farm, and one whose road leads nowhere")
func theOtherTexts() {
    let watch = idleSession([(.fireWatch, elsewhere)])
    run(watch, ticks: 601)
    #expect(watch.shownNote?.text == "There is no road. Without one, nothing gets in or out.")
    var world = town()
    inject(.sawmill, 4, 12, in: &world)
    layRoads(4 ... 5, y: 14, in: &world)
    let mill = phone(world)
    run(mill, ticks: 601)
    #expect(mill.shownNote?.text == "Its road doesn't reach the town. Nothing gets in or out.")
}

@MainActor
@Test("scenario: food comes first")
func foodComesFirst() {
    let session = idleSession([(.fireWatch, elsewhere)])
    session.isUnderSheet = true
    run(session, ticks: 50)
    inject(.farm, away.x, away.y, in: &session.world)
    run(session, ticks: 650)
    #expect(session.shownNote == nil)
    session.isUnderSheet = false
    session.step()
    #expect(session.shownNote?.title == "Farm stands idle")
}

@MainActor
@Test("scenario: the road was built meanwhile")
func theRoadWasBuiltMeanwhile() {
    let session = idleSession([(.farm, away)])
    session.isUnderSheet = true
    run(session, ticks: 601)
    for x in 9 ... 11 {
        session.world.enqueue(.place(.road, at: at(x: x, y: 10)))
    }
    session.step()
    session.isUnderSheet = false
    run(session, ticks: 5)
    #expect(session.shownNote == nil)
}

@MainActor
@Test("scenario: the second idle building is named too")
func theSecondIdleBuildingIsNamedToo() {
    let session = idleSession([(.farm, away), (.sawmill, elsewhere)])
    run(session, ticks: 601)
    #expect(session.shownNote?.title == "Farm stands idle")
    session.dismissNote()
    run(session, ticks: 599)
    #expect(session.shownNote == nil)
    session.step()
    #expect(session.shownNote?.title == "Sawmill stands idle")
    session.dismissNote()
    run(session, ticks: 1300)
    #expect(session.shownNote == nil)
}

// MARK: - The tool strip

@MainActor
@Test("scenario: the Mac says it under the pointer")
func theMacSaysItUnderThePointer() {
    let session = wide()
    session.confirmsBuildingPlacement = false
    session.selectTool(.place(.farm))
    session.handleHover(at: beside)
    #expect(session.armedRoadLine(idiom: .mac) == nil)
    session.handleHover(at: away)
    #expect(session.armedRoadLine(idiom: .mac) == noRoad)
}

@MainActor
@Test("scenario: an iPad before the first tap")
func anIPadBeforeTheFirstTap() {
    var world = town()
    world.camera = Camera(centerX: Double(away.x), centerY: Double(away.y), zoom: 1)
    let session = wide(world)
    session.selectTool(.place(.farm))
    #expect(session.armedRoadLine(idiom: .pad) == nil)
    session.beginPendingPlacement(kind: .farm, at: away)
    #expect(session.armedRoadLine(idiom: .pad) == noRoad)
    #expect(session.armedRoadLine(idiom: .phone) == nil)
}

/// The strip as SwiftUI lays it out: as wide as it likes, or in a room `width` points wide.
@MainActor
private func stripSize(_ session: GameSession, idiom: HUDIdiom, width: CGFloat? = nil) -> CGSize {
    let renderer = ImageRenderer(content: ToolStripView(session: session, idiom: idiom))
    renderer.proposedSize = ProposedViewSize(width: width, height: nil)
    return renderer.cgImage.map { CGSize(width: $0.width, height: $0.height) } ?? .zero
}

@MainActor
@Test("scenario: the strip keeps its width", arguments: Language.shipped)
func theStripKeepsItsWidth(language: Language) {
    Language.$scoped.withValue(language) {
        var world = town()
        layRoads(4 ... 5, y: 14, in: &world)
        let session = wide(world)
        session.confirmsBuildingPlacement = false
        session.selectTool(.place(.farm))
        for idiom in [HUDIdiom.pad, .mac, .tv] {
            var lines: [String?] = []
            var sizes: [CGSize] = []
            var narrow: [CGSize] = []
            for site in [beside, away, at(x: 4, y: 12)] {
                session.handleHover(at: site)
                lines.append(session.armedRoadLine(idiom: idiom))
                sizes.append(stripSize(session, idiom: idiom))
                narrow.append(stripSize(session, idiom: idiom, width: 360))
            }
            #expect(lines == [nil, GameText.string("placement.bar.noRoad"), GameText.string("placement.bar.cutOff")])
            #expect(Set(sizes.map(\.width)).count == 1, "\(idiom): \(sizes.map(\.width))")
            #expect(Set(narrow.map(\.width)).count == 1)
            // The line adds height, and where the room is short it wraps instead of being cut.
            #expect(sizes[1].height > sizes[0].height && sizes[2].height > sizes[0].height)
            #expect(narrow[2].height - narrow[0].height > sizes[2].height - sizes[0].height)
        }
    }
}

@MainActor
@Test("the strip keeps room for the road lines only while a road is needed")
func theStripKeepsRoomOnlyForARoad() {
    let session = wide()
    session.selectTool(.place(.farm))
    #expect(session.roadLineReserve(idiom: .mac) == [noRoad, cutOff])
    #expect(session.roadLineReserve(idiom: .phone).isEmpty)
    session.selectTool(.place(.forester))
    #expect(session.roadLineReserve(idiom: .mac).isEmpty)
    session.selectTool(.place(.road))
    #expect(session.roadLineReserve(idiom: .mac).isEmpty)
}

// MARK: - The first step

@MainActor
@Test("scenario: a farm without a road doesn't count")
func aFarmWithoutARoadDoesNotMeetTheStep() {
    var world = town()
    inject(.farm, away.x, away.y, in: &world)
    #expect(!FirstStepsGuide.steps(metIn: world, ledger: FirstStepsLedger(tax: 0, upkeep: 0)).contains(.farm))
    let road = TileCoordinate(x: away.x - 1, y: away.y)
    placeOperational(.road, at: road, in: &world)
    world.roadGraph.addRoad(at: road)
    #expect(FirstStepsGuide.steps(metIn: world, ledger: FirstStepsLedger(tax: 0, upkeep: 0)).contains(.farm))
}

/// The bar as SwiftUI lays it out on a phone `screen` points wide.
@MainActor
private func barSize(_ content: PlacementBarContent, screen: CGFloat, typeSize: DynamicTypeSize) -> CGSize {
    let view = PlacementBarView(content: content, confirm: {}, cancel: {}, chooseAnother: {})
        .dynamicTypeSize(typeSize)
        .frame(width: screen - 16)
    return ImageRenderer(content: view).cgImage.map { CGSize(width: $0.width, height: $0.height) } ?? .zero
}

@MainActor
@Test(
    "the bar's road lines wrap instead of being cut",
    arguments: Language.shipped, [DynamicTypeSize.large, .accessibility5]
)
func roadLinesWrap(language: Language, typeSize: DynamicTypeSize) {
    Language.$scoped.withValue(language) {
        let materials = PlacementBarContent.materials([.wood: GhostCost(need: 2, have: 0, status: .queueable)], canStart: true)
        var warned = PlacementBarContent(
            kind: .farm, name: BuildTool.place(.farm).displayName, price: "$60", materials: materials, reason: nil
        )
        warned.roadLine = GameText.string("placement.bar.cutOff")
        var offered = PlacementBarContent(
            kind: .road, name: GameText.string("roadGap.missing.many", 60), price: "$300", materials: [], reason: nil
        )
        offered.nextLine = GameText.string("roadGap.next")
        offered.note = GameText.string("roadGap.to.marketplace")
        offered.offersOthers = false
        for screen: CGFloat in [320, 375] {
            let both = barSize(warned, screen: screen, typeSize: typeSize)
            #expect(both.width == screen - 16)
            #expect(both.height >= PlacementBarLayout.rowHeight + 2 * PlacementBarLayout.reasonHeight)
            var longer = warned
            longer.roadLine = Array(repeating: warned.roadLine ?? "", count: 4).joined(separator: " ")
            #expect(barSize(longer, screen: screen, typeSize: typeSize).height > both.height)
            let next = barSize(offered, screen: screen, typeSize: typeSize)
            #expect(next.width == screen - 16)
            #expect(next.height >= PlacementBarLayout.rowHeight + PlacementBarLayout.reasonHeight)
        }
    }
}
