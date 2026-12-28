import Foundation
import Testing
@testable import CityCore
@testable import CityUI

// Scenarios from openspec/changes/fix-playable-foundation/specs/platform-shells.
//
// add-touch-first-placement: these cover commit-on-click, the macOS rule.
// On iOS a palette-armed building tap enters pending placement instead
// (PendingPlacementTests), so tests that tap with a building armed switch
// `confirmsBuildingPlacement` off to stay platform-neutral.

private let enUS = Locale(identifier: "en_US")

// MARK: - Placement rejection feedback

@Test("scenario: material shortfall message names the missing goods")
func scenarioMaterialShortfallMessageNamesTheMissingGoods() {
    #expect(PlacementRejectionText.message(for: .insufficientMaterials([.planks: 2])) == "Needs 2 more planks")
    #expect(
        PlacementRejectionText.message(for: .insufficientMaterials([.planks: 1, .wood: 3]))
            == "Needs 3 more wood, 1 more plank"
    )
}

@Test("scenario: occupied tile message")
func scenarioOccupiedTileMessage() {
    #expect(PlacementRejectionText.message(for: .tileOccupied) == "Tile occupied")
}

@Test("scenario: rejection message expires")
func scenarioRejectionMessageExpires() {
    let hud = HUDViewModel()
    let start = Date(timeIntervalSinceReferenceDate: 1000)
    hud.showRejection("Tile occupied", now: start)
    #expect(hud.rejectionMessage(at: start.addingTimeInterval(1)) == "Tile occupied")
    #expect(hud.rejectionMessage(at: start.addingTimeInterval(2.5)) == nil)
}

@Test("newer rejection replaces the older one")
func newerRejectionReplacesOlder() {
    let hud = HUDViewModel()
    let start = Date(timeIntervalSinceReferenceDate: 1000)
    hud.showRejection("Tile occupied", now: start)
    hud.showRejection("Can't build on water", now: start.addingTimeInterval(2))
    #expect(hud.rejectionMessage(at: start.addingTimeInterval(3)) == "Can't build on water")
}

@MainActor
@Test("tapping an occupied tile shows feedback and enqueues nothing")
func tappingOccupiedTileShowsFeedback() throws {
    let world = World.newGame()
    let townCenter = try #require(world.buildings.values.first { $0.kind == .townCenter })
    let session = GameSession(world: world)
    session.confirmsBuildingPlacement = false
    session.selectTool(.place(.house))

    session.handleTap(at: townCenter.anchor)

    #expect(session.hud.rejectionMessage(at: Date()) == "Already here: \(BuildingKind.townCenter.displayName)")
    #expect(session.world.pendingCommands.isEmpty)
}

@MainActor
@Test("tapping a building the city can't afford says so and enqueues nothing")
func tappingAnUnaffordableBuildingShowsFeedback() {
    let session = GameSession(world: World.fixtureWithTerrain(width: 12, height: 12, fill: .grass, seed: 1))
    session.confirmsBuildingPlacement = false
    session.world.economy.balance = 0
    session.selectTool(.place(.house))

    session.handleTap(at: TileCoordinate(x: 3, y: 4))

    #expect(session.hud.rejectionMessage(at: Date()) == "Not enough money")
    #expect(session.world.pendingCommands.isEmpty)
}

// MARK: - Atlas-backed good icons

@Test("scenario: every good has its shipped icon")
func scenarioEveryGoodHasItsShippedIcon() {
    let missing = Good.allCases.filter { GoodIconLoader.art(for: $0) == nil }
    #expect(missing.isEmpty, "\(missing)")
}

// MARK: - Compact labels

@Test("scenario: compact money value uses grouped digits")
func scenarioCompactMoneyValueUsesGroupedDigits() {
    let hud = HUDViewModel(money: 1000)
    #expect(hud.formattedMoney(locale: enUS) == "$1,000")
}

@Test("scenario: compact layout limits labels to one line")
func scenarioCompactLayoutLimitsLabelsToOneLine() {
    let labels = LayoutDecisions.decisions(for: .compact).labels
    #expect(labels.statValueLineLimit == 1)
    #expect(labels.statCaptionLineLimit == 1)
    #expect(labels.paletteLabelLineLimit == 1)
}

@Test("scenario: palette omits the town center")
func scenarioPaletteOmitsTheTownCenter() {
    let kinds = BuildPalette.kinds
    #expect(kinds.contains(.house) && kinds.contains(.farm) && kinds.contains(.road))
    #expect(!kinds.contains(.townCenter))
}

@Test("scenario: mountain requirement message")
func scenarioMountainRequirementMessage() {
    #expect(PlacementRejectionText.message(for: .needsTerrain(.mountain)) == "Needs mountain ground")
}

@Test("scenario: locked placement message")
func scenarioLockedPlacementMessage() {
    #expect(PlacementRejectionText.message(for: .locked(.mining)) == "Needs Mining research")
}

@Test("scenario: research panel lists tech states")
func scenarioResearchPanelListsTechStates() {
    let rows = ResearchPanelModel(world: World.newGame()).rows
    func state(_ tech: Tech) -> ResearchPanelModel.State? {
        rows.first { $0.tech == tech }?.state
    }
    #expect(state(.scholarship) == .researched)
    #expect(state(.metallurgy) == .locked)
    #expect(state(.milling) == .available)
    #expect(state(.mining) == .available)
    #expect(state(.seafaring) == .available)
}

@Test("research panel marks the current tech with its progress")
func researchPanelMarksCurrentTech() {
    let research = ResearchState(researched: [.scholarship], current: .mining, knowledge: 0, progress: 10)
    var world = World.newGame()
    world.research = research
    let row = ResearchPanelModel(world: world).rows.first { $0.tech == .mining }
    #expect(row?.state == .inProgress)
    #expect(row?.progress == 10)
    #expect(row?.unlocks == "Mine, Charcoal")
}

@MainActor
@Test("palette marks locked buildings")
func paletteMarksLockedBuildings() {
    let session = GameSession(world: World.newGame())
    #expect(session.isLocked(.mine))
    #expect(!session.isLocked(.house))
}

@Test("a closed building reads as not in this chapter")
func aClosedBuildingReadsAsNotInThisChapter() {
    #expect(PlacementRejectionText.message(for: .closed) == "Not in this chapter")
}

@MainActor
@Test("a chapter-closed building is locked in the palette")
func aChapterClosedBuildingIsLockedInThePalette() {
    let chapter = Chapter(
        id: "closed", title: "Closed", intro: "A test.", ending: "Done.", layout: .singleIsland, seed: 1, age: .medieval,
        start: ChapterStart(money: 1000, stock: [:]), closedBuildings: [.farm],
        goals: [GoalState(goal: .age(.renaissance))], reward: .banner("Test")
    )
    let session = GameSession(world: World.newGame(chapter: chapter, difficulty: .normal, culture: .northernEuropean))
    #expect(session.isLocked(.farm))
    #expect(session.drawerCaption(for: .farm) == "Not in this chapter")
    #expect(!session.isLocked(.house))
}
