#if canImport(AppKit)
import AppKit
#endif
import Testing
@testable import CityCore
@testable import CityUI

// Scenarios from openspec/changes/let-a-wood-last: platform-shells / Forestry
// in the inspector and while placing, and Count capsule over the ghost.

private let hutAnchor = TileCoordinate(x: 6, y: 4)
private let foresterAnchor = TileCoordinate(x: 8, y: 4)

/// A grass map with `trees` trees in the first tiles of the hut's reach.
private func camp(trees: Int) -> World {
    var world = World.fixtureWithTerrain(width: 16, height: 12, fill: .grass, seed: 1)
    for x in 0 ..< trees {
        world.terrainGrid[2 * world.mapWidth + 4 + x % 6] = .forest
        if x >= 6 { world.terrainGrid[3 * world.mapWidth + 4 + x % 6] = .forest }
    }
    return world
}

private func stand(_ kind: BuildingKind, at anchor: TileCoordinate, in world: inout World) {
    let id = EntityID(raw: world.nextEntityRaw)
    world.nextEntityRaw &+= 1
    world.buildings[id] = Building(id: id, kind: kind, anchor: anchor, state: .operational)
    for tile in BuildingCatalog.spec(for: kind).footprint.tiles(anchor: anchor) {
        world.occupiedTiles[tile] = id
    }
}

private func card(at tile: TileCoordinate, in world: World) -> InspectorViewModel {
    let snapshot = world.snapshot()
    return InspectorViewModel.make(from: snapshot, tile: tile, buildings: snapshot.buildings)
}

private func hutLines(trees: Int, forester: Bool) -> [String] {
    var world = camp(trees: trees)
    stand(.lumberjackHut, at: hutAnchor, in: &world)
    if forester { stand(.forester, at: foresterAnchor, in: &world) }
    return card(at: hutAnchor, in: world).frontLines
}

@Test("scenario: a hut's card says how long its trees last")
func scenarioAHutsCardSaysHowLongItsTreesLast() {
    // 9 trees at 8 seconds each.
    #expect(hutLines(trees: 9, forester: false) == ["Trees in reach: 9", "Lasts 0:54 without a forester"])
}

@Test("scenario: a hut's card says that a forester plants there")
func scenarioAHutsCardSaysThatAForesterPlantsThere() {
    #expect(hutLines(trees: 9, forester: true) == ["Trees in reach: 9", "A forester plants here"])
}

@Test("scenario: a bare hut's card waits for the forester's next tree")
func scenarioABareHutsCardWaitsForTheForestersNextTree() {
    #expect(hutLines(trees: 0, forester: true) == ["Trees in reach: 0", "Waits for the forester's next tree"])
    #expect(hutLines(trees: 0, forester: false) == ["Trees in reach: 0"])
}

@Test("scenario: a forester without room is told on the hut's card")
func scenarioAForesterWithoutRoomIsToldOnTheHutsCard() {
    #expect(InspectorViewModel.outlookLine(.foresterWithoutRoom, trees: 4) == "Lasts 0:24: the forester has no room here")
    #expect(InspectorViewModel.outlookLine(.foresterWithoutRoom, trees: 0) == nil)
}

@Test("scenario: a hut in an old forest says that trees grow back")
func scenarioAHutInAnOldForestSaysThatTreesGrowBack() {
    #expect(InspectorViewModel.outlookLine(.regrows, trees: 0) == "Felled trees grow back here")
}

@Test("scenario: a forester's card says how fast it plants")
func scenarioAForestersCardSaysHowFastItPlants() {
    var world = camp(trees: 0)
    stand(.forester, at: foresterAnchor, in: &world)
    world.calendar = CalendarState(startYear: 1200, isActive: true)
    #expect(card(at: foresterAnchor, in: world).frontLines.contains("Plants a tree every 5 s, every 10 s in winter"))
    world.calendar = .inactive
    #expect(card(at: foresterAnchor, in: world).frontLines.contains("Plants a tree every 5 s"))
}

@Test("scenario: the capsule says how long the trees last")
func scenarioTheCapsuleSaysHowLongTheTreesLast() {
    #expect(AreaCountCapsuleModel.text(kind: .lumberjackHut, count: 11, outlook: .runsOut)
        == "11 trees in reach\nLasts 1:06 without a forester")
    #expect(AreaCountCapsuleModel.tone(kind: .lumberjackHut, count: 3, outlook: .runsOut) == .low)
}

@MainActor
@Test("scenario: the capsule says that a forester plants there")
func scenarioTheCapsuleSaysThatAForesterPlantsThere() throws {
    var world = camp(trees: 3)
    stand(.forester, at: foresterAnchor, in: &world)
    let session = GameSession(world: world)
    session.selectTool(.place(.lumberjackHut))
    session.handleHover(at: hutAnchor)
    let capsule = try #require(session.areaCountCapsule)
    #expect(capsule.text == "3 trees in reach\nA forester plants here")
    // It won't run dry, so it doesn't warn.
    #expect(capsule.tone == .neutral)
    #expect(AreaCountCapsuleModel.text(kind: .lumberjackHut, count: 0, outlook: .forester)
        == "No trees in reach\nA forester plants here")
    #expect(AreaCountCapsuleModel.tone(kind: .lumberjackHut, count: 0, outlook: .forester) == .neutral)
}

@Test("the forester's and lumberjack's words are German too")
func woodWordsInGerman() {
    Language.$scoped.withValue(.de) {
        #expect(InspectorViewModel.outlookLine(.forester, trees: 0) == "Wartet auf den nächsten Baum des Försters")
        #expect(InspectorViewModel.outlookLine(.forester, trees: 2) == "Hier pflanzt ein Förster")
        #expect(InspectorViewModel.outlookLine(.runsOut, trees: 9) == "Reicht 0:54 ohne Förster")
        #expect(InspectorViewModel.outlookLine(.foresterWithoutRoom, trees: 4)
            == "Reicht 0:24: Der Förster hat hier keinen Platz")
        #expect(InspectorViewModel.outlookLine(.regrows, trees: 1) == "Gefällte Bäume wachsen hier nach")
        #expect(InspectorViewModel.plantingLine(winter: true) == "Pflanzt alle 5 s einen Baum, im Winter alle 10 s")
    }
}

#if canImport(AppKit)
/// The capsule's text does not wrap or shrink: every line has to fit a 375 pt phone.
@Test("the capsule's lines fit a narrow phone", arguments: [Language.en, .de])
func capsuleLinesFitANarrowPhone(language: Language) throws {
    let metrics = AreaCountCapsuleLayout.metrics(for: .phone)
    let font = NSFont.systemFont(ofSize: metrics.fontSize, weight: .semibold)
    let room = 375 - 2 * (PlacementHUDLayout.edgeMargin + metrics.padding.width)
    try Language.$scoped.withValue(language) {
        for outlook in [WoodOutlook.forester, .foresterWithoutRoom, .regrows, .runsOut] {
            // More trees than any reach holds.
            let text = try #require(AreaCountCapsuleModel.text(kind: .lumberjackHut, count: 99, outlook: outlook))
            for line in text.split(separator: "\n") {
                let width = (String(line) as NSString).size(withAttributes: [.font: font]).width
                #expect(width <= room, "\(line): \(width)")
            }
        }
    }
}
#endif
