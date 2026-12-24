import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// The strip and the undo button in the landscape row of a phone or tablet. Spec:
// `platform-shells` / Tool strip, beside the undo button (#534).
#if canImport(AppKit)

@MainActor
private func armedSession(_ kind: BuildingKind, idiom: HUDIdiom = .phone) -> GameSession {
    var world = World.fixtureWithTerrain(width: 24, height: 24, fill: .grass, seed: 1)
    world.camera = Camera(centerX: 12, centerY: 12, zoom: 1)
    world.economy.balance = 100_000
    world.testMaterialCredits = [.wood: 99, .planks: 99, .iron: 99]
    let session = GameSession(world: world)
    session.showsPhonePanels = idiom == .phone
    session.showsUndoPill = idiom.isTouch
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

/// The bottom row of an 11-inch iPad held sideways.
@MainActor
private let padLayout = HUDLayout.make(size: CGSize(width: 1180, height: 820), idiom: .pad)
@MainActor
private let padRow = 1180 - 2 * padLayout.margin - padLayout.railInset

private let sixDigits = [Good.wood: 999_000, .planks: 999_000, .iron: 999_000]

/// How wide the strip draws itself with room to spare.
@MainActor
private func drawnWidth(_ session: GameSession) -> CGFloat {
    NSHostingController(rootView: ToolStripView(session: session, idiom: .pad).fixedSize())
        .sizeThatFits(in: CGSize(width: 2000, height: 200)).width
}

/// Spec: in the middle of the row, or left of it by what the undo button's slot is short of room.
@MainActor
@Test(
    "the strip is centred unless the undo button's slot needs the room",
    arguments: [Language.de, .en], [CGFloat(760), 0, 1600]
)
func theStripIsCentredWhereTheSlotFits(language: Language, width: CGFloat) throws {
    try Language.$scoped.withValue(language) {
        // Zero stands for the iPad's own row, beside its minimap.
        let minimap = width == 0 ? MinimapLayout.cardSize(for: padLayout).width : nil
        let row = width == 0 ? padRow : width
        let part = row - (minimap.map { $0 + StripAndUndoLayout.spacing } ?? 0)
        let slotStart = part - StripAndUndoLayout.slot(beside: part) - StripAndUndoLayout.spacing
        for kind in BuildPalette.kinds {
            let session = armedSession(kind, idiom: .pad)
            session.world.testMaterialCredits = sixDigits
            let glass = drawnWidth(session)
            let strip = try #require(landscapeRow(
                session, width: row, minimap: minimap, strip: ToolStripView(session: session, idiom: .pad)
            )["strip"])
            if part / 2 + glass / 2 <= slotStart {
                #expect(abs(strip.midX - part / 2) < 1, "\(kind) fits in the middle: \(strip.midX)")
            } else if glass <= slotStart {
                #expect(abs(strip.midX + glass / 2 - slotStart) < 1, "\(kind): \(strip.midX), \(glass)")
            } else {
                // The strip takes a second row or rewraps to fit, and can end up narrower than its part.
                #expect(strip.midX >= slotStart / 2 - 1 && strip.midX <= part / 2 + 1, "\(kind): \(strip.midX)")
            }
        }
    }
}

struct HeldRow: CustomTestStringConvertible, Sendable {
    let name: String
    let idiom: HUDIdiom

    var testDescription: String {
        name
    }

    static let all = [
        HeldRow(name: "SE", idiom: .phone),
        HeldRow(name: "iPhone 17", idiom: .phone),
        HeldRow(name: "iPad 11-inch", idiom: .pad)
    ]

    @MainActor
    var width: CGFloat {
        switch name {
        case "SE": LandscapePhone.se.rowWidth
        case "iPhone 17": LandscapePhone.iPhone17.rowWidth
        default: padRow
        }
    }

    @MainActor
    var minimap: CGFloat? {
        idiom == .pad ? MinimapLayout.cardSize(for: padLayout).width : nil
    }
}

@MainActor
@Test("the strip stays put when the undo button appears, a stock losing a digit too", arguments: HeldRow.all)
func theStripStaysPutWhenUndoAppears(_ test: HeldRow) throws {
    for kind in [BuildingKind.house, .lumberjackHut, .granary] {
        let session = armedSession(kind, idiom: test.idiom)
        // A house's planks go from 100 to 96.
        session.world.testMaterialCredits = [.wood: 95, .planks: 95, .iron: 95]
        func strip() throws -> CGRect {
            try #require(landscapeRow(
                session, width: test.width, minimap: test.minimap,
                strip: ToolStripView(session: session, idiom: test.idiom)
            )["strip"])
        }
        let before = try strip()
        session.handleTap(at: TileCoordinate(x: 3, y: 3))
        session.step()
        #expect(session.visibleUndoPill != nil, "\(kind) offers no undo")
        let after = try strip()
        #expect(before.midX == after.midX, "\(kind): \(before) then \(after)")
        #expect(before.width == after.width)
    }
}

/// A route banner with no tool armed is narrower than the row.
@MainActor
@Test("a banner alone stays centred in the row")
func narrowContentStaysCentred() throws {
    let session = armedSession(.house, idiom: .pad)
    session.clearTool()
    #expect(!session.reservesUndoSlot)
    let strip = try #require(landscapeRow(
        session, width: 1050, minimap: nil, strip: Color.clear.frame(width: 200, height: 48)
    )["strip"])
    #expect(strip.midX == 525)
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

@MainActor
@Test("an iPad's open tray hides the strip, guide or not, and the Mac keeps no slot")
func noSlotOffTheiPhoneWithoutAStrip() {
    let pad = armedSession(.house, idiom: .pad)
    pad.firstStepsGuide = FirstStepsGuide(met: [], ledger: FirstStepsLedger(tax: 0, upkeep: 0))
    #expect(pad.reservesUndoSlot)
    pad.buildRail.toggle(.town)
    #expect(!pad.reservesUndoSlot)
    #expect(!armedSession(.house, idiom: .mac).reservesUndoSlot)
}
#endif
