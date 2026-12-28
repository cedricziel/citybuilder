#if canImport(AppKit)
import CityCore
import SwiftUI
import Testing
@testable import CityUI

/// The card of a warehouse or marketplace whose road serves nothing. Spec: `platform-shells` /
/// Inspector names what stops a building (#803).
@MainActor
struct StoreRoadCardTests {
    /// The text width of the card on an iPhone, the SE's included.
    private static let width = InspectorCalloutLayout.width(for: .phone) - 2 * InspectorCalloutLayout.padding.width

    private func height(of text: String) -> CGFloat {
        NSHostingView(rootView: ProblemAlert(text: text).frame(width: Self.width).fixedSize(horizontal: false, vertical: true))
            .fittingSize.height
    }

    private func card(of kind: BuildingKind) -> InspectorViewModel {
        var world = World.fixtureWithTerrain(width: 8, height: 8, fill: .grass, seed: 1)
        let anchor = TileCoordinate(x: 2, y: 2)
        world.enqueue(.place(kind, at: anchor))
        world.enqueue(.place(.road, at: TileCoordinate(x: 1, y: 2)))
        for _ in 0 ..< 200 {
            world.tick()
        }
        let snapshot = world.snapshot()
        return InspectorViewModel.make(from: snapshot, tile: anchor, buildings: snapshot.buildings)
    }

    @Test("the bar says what a cut-off store or marketplace lacks", arguments: [
        (
            BuildingKind.warehouse, "This road doesn't reach the rest of your town.",
            "Diese Straße führt nicht in den Rest deiner Stadt."
        ),
        (.marketplace, "This road reaches nothing to stock it.", "Über diese Straße kommt keine Ware her.")
    ])
    func theBarSaysWhatACutOffStoreLacks(kind: BuildingKind, english: String, german: String) {
        var world = roadGapWorld()
        layRoads(4 ... 6, y: 10, in: &world)
        let session = phoneSession(world)
        // Just above the road.
        let tile = at(x: 4, y: 10 - BuildingCatalog.spec(for: kind).footprint.height)
        #expect(session.roadLine(for: kind, at: tile) == english)
        Language.$scoped.withValue(.de) {
            #expect(session.roadLine(for: kind, at: tile) == german)
        }
    }

    @Test("an old town's cut-off stores are named one card at a time")
    func anOldTownsCutOffStoresAreNamedOneCardAtATime() {
        var world = roadGapWorld()
        inject(.townCenter, 12, 7, in: &world)
        layRoads(12 ... 14, y: 10, in: &world)
        inject(.warehouse, 7, 9, in: &world)
        inject(.warehouse, 3, 3, in: &world)
        let session = phoneSession(world)
        func run(ticks: Int) {
            for _ in 0 ..< ticks {
                session.step()
            }
        }
        run(ticks: 601)
        #expect(session.shownNote?.title == "Warehouse stands idle")
        session.dismissNote()
        run(ticks: 599)
        #expect(session.shownNote == nil)
    }

    @Test("scenario: a cut-off warehouse and marketplace say so on their cards")
    func scenarioCutOffStoresSaySoOnTheirCards() {
        #expect(card(of: .warehouse).problem == "Its road doesn't reach the rest of your town")
        #expect(card(of: .marketplace).problem == "Its road reaches nothing to stock it")
        Language.$scoped.withValue(.de) {
            #expect(card(of: .warehouse).problem == "Die Straße führt nicht in den Rest deiner Stadt")
            #expect(card(of: .marketplace).problem == "Über die Straße kommt keine Ware her")
        }
    }

    @Test("the lines take two lines at most on the card", arguments: [BuildingIssue.noRoadToTown, .nothingToStock])
    func theLinesTakeTwoLinesAtMost(issue: BuildingIssue) {
        for language in [Language.en, .de] {
            Language.$scoped.withValue(language) {
                #expect(height(of: InspectorViewModel.problemText(issue)) <= height(of: "one\ntwo"))
            }
        }
    }
}
#endif
