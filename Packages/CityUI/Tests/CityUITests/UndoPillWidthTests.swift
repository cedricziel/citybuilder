import Foundation
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

#if canImport(AppKit)

// The pill on a landscape iPhone, between the tool strip and the minimap.
// Spec: `platform-shells` / Undo after placing.

/// The row beside the thumb rail, inside the safe area and the HUD's margins.
struct LandscapePhone: CustomTestStringConvertible, Sendable {
    let name: String
    let size: CGSize
    var side: CGFloat = 0

    var testDescription: String {
        name
    }

    var layout: HUDLayout {
        HUDLayout.make(size: CGSize(width: size.width - 2 * side, height: size.height), idiom: .phone)
    }

    var rowWidth: CGFloat {
        size.width - 2 * side - 2 * layout.margin - layout.railInset
    }

    static let se = LandscapePhone(name: "SE", size: CGSize(width: 667, height: 375))
    static let iPhone17 = LandscapePhone(name: "iPhone 17", size: CGSize(width: 874, height: 402), side: 62)
}

/// The Mac's text styles are smaller, so the test names the iPhone's sizes.
private let phoneFonts = UndoPillFonts(
    title: .system(size: 15, weight: .semibold), action: .system(size: 13, weight: .semibold)
)

/// Where each thing of the row ends up.
private final class Frames {
    var frames: [String: CGRect] = [:]

    func record(_ name: String, _ proxy: GeometryProxy) -> Color {
        frames[name] = proxy.frame(in: .named("row"))
        return .clear
    }
}

/// The bottom row as `CityRootView` lays it out: the tool strip and the
/// pill's slot, then the minimap when shown. Gives each one's frame.
@MainActor
func landscapeRow(
    _ session: GameSession, width: CGFloat, minimap: CGFloat?, strip: some View, fonts: UndoPillFonts = UndoPillFonts()
) -> [String: CGRect] {
    let frames = Frames()
    let row = HStack(alignment: .bottom, spacing: 8) {
        StripAndUndoLayout(reservesSlot: session.reservesUndoSlot) {
            strip.background(GeometryReader { frames.record("strip", $0) })
            UndoPillView(session: session, fonts: fonts)
                .background(GeometryReader { frames.record("pill", $0) })
        }
        if let minimap {
            Color.clear.frame(width: minimap, height: 80)
                .background(GeometryReader { frames.record("minimap", $0) })
        }
    }
    .frame(width: width)
    .coordinateSpace(name: "row")
    _ = ImageRenderer(content: row).cgImage
    return frames.frames
}

struct PillCase: CustomTestStringConvertible, Sendable {
    let language: Language
    let phone: LandscapePhone
    let tier: UndoPillTier
    /// Off by default on iPhone; on, it leaves the pill its narrowest slot.
    var minimap = false

    var testDescription: String {
        "\(language.rawValue), \(phone.name)\(minimap ? ", minimap" : ""): \(tier)"
    }
}

@MainActor
private func makeSession() -> GameSession {
    var world = World.fixtureWithTerrain(width: 24, height: 24, fill: .grass, seed: 1)
    world.camera = Camera(centerX: 12, centerY: 12, zoom: 1)
    world.economy.balance = 1000
    let session = GameSession(world: world)
    session.showsPhonePanels = true
    session.showsUndoPill = true
    session.confirmsBuildingPlacement = false
    return session
}

@MainActor
private func swipedRoad() -> GameSession {
    let session = makeSession()
    session.selectedTool = .place(.road)
    for x in 3 ..< 8 {
        session.handleDrag(at: TileCoordinate(x: x, y: 10))
        session.step()
    }
    session.handleDragEnd(completed: true)
    session.step()
    return session
}

@MainActor
private func placedHut() -> GameSession {
    let session = makeSession()
    session.selectedTool = .place(.lumberjackHut)
    session.handleTap(at: TileCoordinate(x: 3, y: 3))
    session.step()
    return session
}

@MainActor
private func pillWidth(_ session: GameSession, on phone: LandscapePhone, minimap: Bool) -> CGFloat {
    landscapeRow(
        session, width: phone.rowWidth, minimap: minimap ? MinimapLayout.cardSize(for: phone.layout).width : nil,
        strip: Color.clear.frame(height: 48), fonts: phoneFonts
    )["pill"]?.width ?? 0
}

@MainActor
private func width(of tier: UndoPillTier, for session: GameSession) throws -> CGFloat {
    let pill = try #require(session.visibleUndoPill)
    let content = UndoPillContent(pill: pill, tier: tier, fonts: phoneFonts) {}
        .fixedSize()
    return NSHostingController(rootView: content).sizeThatFits(in: CGSize(width: 1000, height: 200)).width
}

private let roadCases = [
    PillCase(language: .de, phone: .iPhone17, tier: .short),
    PillCase(language: .de, phone: .se, tier: .compact),
    PillCase(language: .en, phone: .iPhone17, tier: .full),
    PillCase(language: .en, phone: .se, tier: .short),
    PillCase(language: .de, phone: .iPhone17, tier: .compact, minimap: true),
    PillCase(language: .en, phone: .iPhone17, tier: .compact, minimap: true)
]

@MainActor
@Test("scenario: a narrow pill shortens its text", arguments: roadCases)
func aNarrowPillShortensItsText(_ test: PillCase) throws {
    try Language.$scoped.withValue(test.language) {
        let session = swipedRoad()
        let expected = try width(of: test.tier, for: session)
        #expect(abs(pillWidth(session, on: test.phone, minimap: test.minimap) - expected) < 1)
    }
}

private let hutCases = [
    PillCase(language: .de, phone: .iPhone17, tier: .full),
    PillCase(language: .de, phone: .se, tier: .compact),
    PillCase(language: .en, phone: .iPhone17, tier: .full),
    PillCase(language: .en, phone: .se, tier: .compact),
    PillCase(language: .de, phone: .se, tier: .compact, minimap: true),
    PillCase(language: .en, phone: .iPhone17, tier: .compact, minimap: true)
]

@MainActor
@Test("a single building has no count to drop", arguments: hutCases)
func aSingleBuildingHasNoCountToDrop(_ test: PillCase) throws {
    try Language.$scoped.withValue(test.language) {
        let session = placedHut()
        let expected = try width(of: test.tier, for: session)
        #expect(abs(pillWidth(session, on: test.phone, minimap: test.minimap) - expected) < 1)
    }
}

@MainActor
@Test("a waiting pill shortens too", arguments: [Language.de, .en])
func aWaitingPillShortensToo(language: Language) throws {
    try Language.$scoped.withValue(language) {
        let session = placedHut()
        session.isPaused = true
        session.undoLastPlacement()
        let expected = try width(of: .compact, for: session)
        #expect(abs(pillWidth(session, on: .se, minimap: true) - expected) < 1)
        #expect(expected <= 199)
    }
}

@MainActor
@Test("the shortest pill keeps a 44-point tap area", arguments: [Language.de, .en])
func theShortestPillKeepsATapArea(language: Language) throws {
    try Language.$scoped.withValue(language) {
        let session = swipedRoad()
        #expect(try width(of: .compact, for: session) >= 44)
        let pill = try #require(session.visibleUndoPill)
        let content = UndoPillContent(pill: pill, tier: .compact, fonts: phoneFonts) {}.fixedSize()
        let size = NSHostingController(rootView: content).sizeThatFits(in: CGSize(width: 1000, height: 200))
        #expect(size.height >= 44)
    }
}

@MainActor
@Test("the short title drops the count")
func theShortTitleDropsTheCount() throws {
    try Language.$scoped.withValue(.de) {
        let pill = try #require(swipedRoad().visibleUndoPill)
        #expect(pill.title.contains("5 Felder"))
        #expect(!pill.shortTitle.contains("Felder"))
        #expect(pill.shortTitle.hasPrefix("Straße gebaut"))
    }
}
#endif
