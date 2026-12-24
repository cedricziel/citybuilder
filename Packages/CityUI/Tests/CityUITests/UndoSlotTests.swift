import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// The strip and the undo button in an iPhone's landscape row. Spec:
// `platform-shells` / Tool strip, beside the undo button (#534).
#if canImport(AppKit)

@MainActor
private func armedSession(_ kind: BuildingKind) -> GameSession {
    var world = World.fixtureWithTerrain(width: 24, height: 24, fill: .grass, seed: 1)
    world.camera = Camera(centerX: 12, centerY: 12, zoom: 1)
    world.economy.balance = 100_000
    world.testMaterialCredits = [.wood: 99, .planks: 99, .iron: 99]
    let session = GameSession(world: world)
    session.showsPhonePanels = true
    session.confirmsBuildingPlacement = false
    session.selectTool(.place(kind))
    return session
}

@MainActor
private func stripHeight(_ session: GameSession, row: CGFloat, minimap: CGFloat?) -> CGFloat {
    let strip = ToolStripView(session: session, idiom: .phone)
    return landscapeRow(session, width: row, minimap: minimap, strip: strip)["strip"]?.height ?? 0
}

struct SlotRow: CustomTestStringConvertible, Sendable {
    let phone: LandscapePhone
    let minimap: Bool
    let language: Language

    var testDescription: String {
        "\(phone.name), \(language.rawValue), minimap \(minimap)"
    }

    static let all: [SlotRow] = [LandscapePhone.se, .iPhone17].flatMap { phone in
        [false, true].flatMap { minimap in
            [Language.de, .en].map { SlotRow(phone: phone, minimap: minimap, language: $0) }
        }
    }
}

@MainActor
@Test("the strip keeps its rows when the undo button appears beside it", arguments: SlotRow.all)
func theStripKeepsItsRowsWhenUndoAppears(_ test: SlotRow) {
    Language.$scoped.withValue(test.language) {
        for kind in [BuildingKind.house, .lumberjackHut, .granary] {
            let session = armedSession(kind)
            let minimap = test.minimap ? MinimapLayout.cardSize(for: test.phone.layout).width : nil
            let before = stripHeight(session, row: test.phone.rowWidth, minimap: minimap)
            session.handleTap(at: TileCoordinate(x: 3, y: 3))
            session.step()
            #expect(session.visibleUndoPill != nil, "\(kind) offers no undo")
            let after = stripHeight(session, row: test.phone.rowWidth, minimap: minimap)
            #expect(before == after, "\(kind): \(before) then \(after)")
        }
    }
}

/// The row an iPad held sideways will share with the pill (#531); the app offers none there yet.
@MainActor
@Test("a wide row gives the pill its whole sentence and leaves the minimap alone", arguments: [Language.de, .en])
func aWideRowKeepsThePillInItsSlot(language: Language) throws {
    try Language.$scoped.withValue(language) {
        let session = armedSession(.house)
        session.handleTap(at: TileCoordinate(x: 3, y: 3))
        session.step()
        let row: CGFloat = 1050
        let frames = landscapeRow(
            session, width: row, minimap: MinimapLayout.mapSize(for: HUDIdiom.pad).width + 8,
            strip: ToolStripView(session: session, idiom: .phone)
        )
        let strip = try #require(frames["strip"])
        let pill = try #require(frames["pill"])
        let map = try #require(frames["minimap"])
        #expect(map.maxX == row)
        #expect(pill.maxX == map.minX - StripAndUndoLayout.spacing)
        #expect(strip.maxX <= pill.minX)
        #expect(strip.width == pill.maxX - StripAndUndoLayout.maximumSlot - StripAndUndoLayout.spacing)
    }
}

@MainActor
@Test("no slot is kept while the build tray hides the strip")
func noSlotWhileTheTrayHidesTheStrip() {
    let session = armedSession(.house)
    #expect(session.reservesUndoSlot)
    session.buildRail.toggle(.town)
    // The first-hour guide keeps the strip up beside an open tray.
    session.firstStepsGuide = FirstStepsGuide(met: [], ledger: FirstStepsLedger(tax: 0, upkeep: 0))
    #expect(session.reservesUndoSlot)
    session.firstStepsGuide = nil
    #expect(!session.reservesUndoSlot)
}
#endif
