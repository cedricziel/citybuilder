import AppKit
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// Slice 1 of openspec/changes/open-market-sheet: a card shows what the player can use.

private func inspect(_ id: EntityID, in world: World) -> InspectorViewModel {
    let snapshot = world.snapshot()
    let anchor = snapshot.buildings[id]?.anchor ?? TileCoordinate(x: 0, y: 0)
    return InspectorViewModel.make(from: snapshot, tile: anchor, buildings: snapshot.buildings)
}

/// A `kind` beside the road of a market strip, out of the town center's way.
private func besideTheRoad(_ kind: BuildingKind) -> (World, EntityID) {
    var (world, _) = marketStrip()
    let id = placeOperational(kind, at: TileCoordinate(x: 12, y: 4), in: &world)
    return (world, id)
}

/// A `kind` on bare grass, far from any road.
private func offTheRoad(_ kind: BuildingKind, state: BuildingState = .operational) -> (World, EntityID) {
    var world = World.fixtureWithTerrain(width: 16, height: 16, fill: .grass, seed: 1)
    let id = placeOperational(kind, at: TileCoordinate(x: 4, y: 4), in: &world)
    world.buildings[id]?.state = state
    return (world, id)
}

@Test("scenario: nothing is wrong, so nothing is said")
func nothingIsWrongSoNothingIsSaid() {
    var (world, id) = besideTheRoad(.warehouse)
    world.roadGraph.addRoad(at: TileCoordinate(x: 12, y: 3))
    let card = inspect(id, in: world)
    #expect(card.title == "Warehouse")
    #expect(card.problem == nil)
    #expect(card.frontLines.allSatisfy { $0.hasPrefix("Supplies") || $0.hasPrefix("Porters:") })
    #expect(card.detailLines.isEmpty)
    #expect(!card.hasDetails)
}

@Test("scenario: a road keeps its card")
func aRoadKeepsItsCard() {
    var world = World.fixtureWithTerrain(width: 8, height: 8, fill: .grass, seed: 1)
    let id = placeOperational(.road, at: TileCoordinate(x: 2, y: 2), in: &world)
    let card = inspect(id, in: world)
    #expect(card.title == "Road")
    #expect(card.frontLines.isEmpty)
    #expect(card.detailLines.isEmpty)
    #expect(card.problem == nil)
    #expect(!card.hasDetails)
}

@Test("an empty tile has no card")
func anEmptyTileHasNoCard() {
    let snapshot = World.fixtureWithTerrain(width: 8, height: 8, fill: .grass, seed: 1).snapshot()
    let card = InspectorViewModel.make(from: snapshot, tile: TileCoordinate(x: 2, y: 2), buildings: snapshot.buildings)
    #expect(card.title == nil)
}

@Test("scenario: a town center speaks plainly")
func aTownCenterSpeaksPlainly() {
    var (world, hub) = marketStrip()
    for index in 0 ..< 5 {
        placeOperational(.house, at: TileCoordinate(x: 4 + index * 3, y: 4), residents: 2, in: &world)
    }
    let house = EntityID(raw: world.nextEntityRaw - 1)
    world.porters = [Porter(id: EntityID(raw: 9999), hub: hub, house: house, path: [], basket: [])]
    #expect(inspect(hub, in: world).frontLines == ["Supplies 5 houses, up to 18 road tiles away", "Porters: 1 of 2 out"])
}

@Test("scenario: a physician names seconds")
func aPhysicianNamesSeconds() {
    let (world, id) = besideTheRoad(.physician)
    #expect(inspect(id, in: world).frontLines.contains("Burns 1 herb every 10 seconds, only while a fever is warned or under way"))
}

@Test("a missing road is the problem on every card", arguments: [BuildingKind.warehouse, .monument, .townCenter])
func aMissingRoadIsTheProblem(_ kind: BuildingKind) {
    let (world, id) = offTheRoad(kind)
    #expect(inspect(id, in: world).problem == "No road: connect it to a road")
}

@Test("A forester without a road is not told to get one", arguments: [BuildingState.operational, .constructing])
func aForesterWithoutARoadIsNotToldToGetOne(_ state: BuildingState) {
    let (world, id) = offTheRoad(.forester, state: state)
    let card = inspect(id, in: world)
    #expect(card.title == "Forester")
    #expect(card.problem?.hasPrefix("No road") != true)
    #expect(!card.frontLines.contains { $0.contains("No road") })
}

@Test("a building site without a road says so too")
func aBuildingSiteWithoutARoadSaysSo() {
    let (world, id) = offTheRoad(.warehouse, state: .constructing)
    #expect(inspect(id, in: world).problem == "No road: connect it to a road")
    #expect(world.snapshot().buildingIssues[id] == nil)
}

@Test("scenario: a site at a fifth")
func aSiteAtAFifth() {
    var (world, id) = offTheRoad(.house, state: .constructing)
    let ticks = BuildingCatalog.spec(for: .house).buildDurationTicks
    world.buildings[id]?.ticksSincePlacement = ticks / 5
    let card = inspect(id, in: world)
    #expect(card.buildProgress == 0.2)
    #expect(card.buildProgressLabel == "Being built, 20 percent")
    Language.$scoped.withValue(.de) {
        #expect(inspect(id, in: world).buildProgressLabel == "Im Bau, 20 Prozent")
    }
    world.buildings[id]?.state = .operational
    #expect(inspect(id, in: world).buildProgress == nil)
}

@Test("scenario: controls are up front", arguments: [BuildingKind.gallery, .caravanserai])
func controlsAreUpFront(_ kind: BuildingKind) {
    let (world, id) = besideTheRoad(kind)
    let card = inspect(id, in: world)
    #expect(card.commission != nil || card.exportPicker != nil)
    #expect(card.detailLines.isEmpty)
}

@MainActor
@Test("a gallery's Commission art shows without Details")
func commissionShowsWithoutDetails() {
    let (world, id) = besideTheRoad(.gallery)
    let view = InspectorView(viewModel: inspect(id, in: world), showsDetails: false, isFramed: false)
    #expect(NSHostingView(rootView: view).fittingSize.height > 0)
}

@MainActor
@Test("Details is for a house and a port")
func whoHasDetails() {
    var (world, hub) = marketStrip()
    let house = placeOperational(.house, at: TileCoordinate(x: 10, y: 4), residents: 2, in: &world)
    let port = placeOperational(.port, at: TileCoordinate(x: 14, y: 4), in: &world)
    let farm = placeOperational(.farm, at: TileCoordinate(x: 20, y: 4), in: &world)
    let session = GameSession(world: world)
    for (id, expected) in [(hub, false), (house, true), (port, true), (farm, false)] {
        session.selectedTile = world.buildings[id]?.anchor
        #expect(session.inspector.hasDetails == expected, "\(String(describing: world.buildings[id]?.kind))")
    }
}

@MainActor
@Test("Esc has no Details to close on a card without them")
func escSkipsMissingDetails() {
    let (world, id) = besideTheRoad(.warehouse)
    let session = GameSession(world: world)
    session.selectedTile = world.buildings[id]?.anchor
    var state = StepBackState(inspectorExpanded: true)
    CityRootView.stepBack(session: session, state: &state)
    #expect(session.selectedTile == nil)
    // Details stays chosen for the next house.
    #expect(state.inspectorExpanded)
}

@Test("no card counts in ticks or names tiles by number", arguments: [Language.en, .de])
func noCardTalksLikeADeveloper(_ language: Language) throws {
    let words = ["tick", "interval", "intervall", "operational", "betriebsbereit"]
    let pair = try Regex(#"\(\d+, ?\d+\)"#)
    Language.$scoped.withValue(language) {
        for kind in BuildingKind.allCases {
            for state in [BuildingState.operational, .constructing] {
                let (world, id) = offTheRoad(kind, state: state)
                let card = inspect(id, in: world)
                let lines = card.frontLines + card.detailLines + [card.problem].compactMap(\.self)
                for line in lines {
                    #expect(!words.contains { line.lowercased().contains($0) }, "\(kind): \(line)")
                    #expect(!line.contains(pair), "\(kind): \(line)")
                }
            }
        }
    }
}
