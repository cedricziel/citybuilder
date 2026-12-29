#if canImport(AppKit)
import AppKit
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// Spec `platform-shells`: a card says what stops the building first, then what helps, then the rest.

/// The smallest phone, upright and on its side.
private let phones = [CalloutPhone.all[0], CalloutPhone.all[3]]
private let offRoad = TileCoordinate(x: 4, y: 8)

private final class Record {
    var parts: [CalloutPart: CGRect] = [:]
    var card = CGRect.zero
    var targets: [CGRect] = []
}

/// The card of `session`'s selection on `phone`, laid out until it rests.
@MainActor
private func layOut(_ session: GameSession, on phone: CalloutPhone) -> (Record, NSHostingView<AnyView>) {
    let record = Record()
    let layout = HUDLayout.make(size: phone.size, idiom: .phone)
    let safe = CGSize(width: phone.size.width, height: phone.size.height - phone.top - phone.bottom)
    let view = InspectorCalloutView(
        session: session, viewModel: session.inspector, tile: session.selectedTile ?? offRoad,
        layout: layout, showsMinimap: true, isExpanded: .constant(false)
    )
    .overlayPreferenceValue(CalloutPartsKey.self) { anchors in
        GeometryReader { proxy in
            let parts = anchors.mapValues { proxy[$0] }
            Color.clear.onChange(of: parts, initial: true) { record.parts = parts }
        }
    }
    .overlayPreferenceValue(CalloutCardFrame.self) { anchor in
        GeometryReader { proxy in
            let card = anchor.map { proxy[$0] } ?? .zero
            Color.clear.onChange(of: card, initial: true) { record.card = card }
        }
    }
    .overlayPreferenceValue(CalloutTouchFrames.self) { frames in
        GeometryReader { proxy in
            let targets = frames.map { proxy[$0.target] }
            Color.clear.onChange(of: targets, initial: true) { record.targets = targets }
        }
    }
    .environment(\.calloutTouchMinimum, 44)
    // A phone's scroll bars take no width. A Mac that always shows them, as CI's does, narrows
    // the card, and the parts in its scroll view are then reported where they are not drawn.
    .scrollIndicators(.never)
    .frame(width: safe.width, height: safe.height)
    let host = NSHostingView(rootView: AnyView(view))
    host.frame = CGRect(origin: .zero, size: phone.size)
    host.additionalSafeAreaInsets = phone.insets
    let window = testWindow(contentRect: host.frame)
    window.contentView = host
    var before: [CalloutPart: CGRect] = [:]
    for turn in 0 ..< 40 {
        host.layoutSubtreeIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.03))
        if turn > 4, record.parts == before { break }
        before = record.parts
    }
    return (record, host)
}

/// A town with its road on row 10, and `kind` two rows above it with no road of its own.
@MainActor
private func cutOff(_ kind: BuildingKind, configure: (inout World, EntityID) -> Void) -> GameSession {
    var world = roadGapWorld()
    inject(.townCenter, 12, 7, in: &world)
    layRoads(12 ... 14, y: 10, in: &world)
    let id = inject(kind, offRoad.x, offRoad.y, in: &world)
    configure(&world, id)
    world.tick()
    return session(inspecting: world, at: offRoad)
}

/// The card lies inside the screen, and every part whole inside it. A sideways phone is too short for
/// that: its card scrolls, and only what stops the building and what shows the way must be in sight.
@MainActor
private func expectNothingCut(_ record: Record, on phone: CalloutPhone) {
    let screen = CGRect(origin: .zero, size: CGSize(width: phone.size.width, height: phone.size.height - phone.top))
    let isShort = phone.size.width > phone.size.height
    #expect(screen.contains(record.card), "\(record.card)")
    for (part, frame) in record.parts where !isShort || part == .notice || part == .showMe || part == .shortageButton {
        #expect(record.card.insetBy(dx: -0.5, dy: -0.5).contains(frame), "\(part) \(frame) in \(record.card)")
    }
}

@MainActor
@Test(
    "a waiting site without a road: the road notice and Show me, then what helps", .closesWindows,
    arguments: [BuildingKind.house, .sawmill, .port, .shipyard], phones
)
func waitingSiteWithoutARoad(kind: BuildingKind, phone: CalloutPhone) throws {
    try Language.$scoped.withValue(.de) {
        let session = cutOff(kind) { world, id in
            world.buildings[id]?.state = .constructing
            world.buildings[id]?.constructionState = .waitingForMaterials
            world.buildings[id]?.materialsDelivered = [:]
        }
        let (record, host) = layOut(session, on: phone)
        keepShot(host, "waiting-\(kind)-\(phone.name)")
        let notice = try #require(record.parts[.notice])
        let showMe = try #require(record.parts[.showMe])
        let wait = try #require(record.parts[.wait])
        #expect(notice.maxY <= showMe.minY)
        #expect(showMe.maxY <= wait.minY)
        for (part, frame) in record.parts where part != .notice && part != .showMe {
            #expect(showMe.maxY <= frame.minY, "\(part)")
        }
        expectNothingCut(record, on: phone)
    }
}

@MainActor
@Test("a house without a road that has beer: the road notice and Show me, then its needs and its lines", .closesWindows, arguments: phones)
func houseWithBeerWithoutARoad(phone: CalloutPhone) throws {
    try Language.$scoped.withValue(.de) {
        let town = PortTown.islandGame()
        town.addHomeStore()
        let house = town.addCitizens(at: TileCoordinate(x: 20, y: 11))
        town.session.world.populations[house]?.addStock(.beer, amount: 3)
        town.session.showsPhonePanels = true
        town.session.step()
        town.session.selectedTile = TileCoordinate(x: 20, y: 11)
        let session = town.session
        let (record, host) = layOut(session, on: phone)
        keepShot(host, "house-beer-\(phone.name)")
        let notice = try #require(record.parts[.notice])
        let showMe = try #require(record.parts[.showMe])
        let beer = try #require(session.inspector.frontLines.first { $0.contains("Bier") })
        #expect(notice.maxY <= showMe.minY)
        for (part, frame) in record.parts where part != .notice && part != .showMe {
            #expect(showMe.maxY <= frame.minY, "\(part)")
        }
        #expect(record.parts[.line(beer)] != nil)
        expectNothingCut(record, on: phone)
    }
}

@MainActor
@Test(
    "a house without beer: the reason before its needs, its button always in sight", .closesWindows,
    arguments: phones, [HouseTier.citizens, .merchants]
)
func houseWithoutBeer(phone: CalloutPhone, tier: HouseTier) throws {
    try Language.$scoped.withValue(.de) {
        let town = PortTown.islandGame()
        town.addHomeStore()
        let house = town.addCitizens(at: TileCoordinate(x: 17, y: 5), isFed: true)
        if tier == .merchants {
            town.session.world.populations[house]?.tier = tier
            for good in tier.needs(in: town.session.world.culture) where good != .beer {
                town.session.world.populations[house]?.addStock(good, amount: 60)
            }
            town.session.world.populations[house]?.setShort(.beer, true)
        }
        // Sold out, the reason is at its longest: until when, and where the hops grow.
        let left = town.session.world.marketLeft(.beer, .bought)
        town.session.world.market.record(left, of: .beer, .bought)
        town.step()
        town.session.showsPhonePanels = true
        town.session.selectedTile = TileCoordinate(x: 17, y: 5)
        let session = town.session
        let (record, host) = layOut(session, on: phone)
        keepShot(host, "house-without-beer-\(tier)-\(phone.name)")
        let reason = try #require(record.parts[.shortage])
        let button = try #require(record.parts[.shortageButton])
        let needs = try #require(record.parts[.needs])
        #expect(reason.maxY <= needs.minY)
        #expect(button.height >= 44)
        // On a sideways phone the needs scroll under the button.
        if phone.size.height > phone.size.width {
            #expect(needs.maxY <= button.minY)
        }
        expectNothingCut(record, on: phone)
    }
}

/// The card of a merchants' house with no beer while the market still sells it, and of a hungry
/// house, on a screen `height` points low. An iPhone's text is taller than a Mac's, so a lower
/// screen stands for the largest sizes.
@MainActor
@Test(
    "a card on a low screen keeps its footer's targets on it", .closesWindows,
    arguments: [CGFloat(375), 340], Language.shipped
)
func footerStaysOnALowScreen(height: CGFloat, language: Language) throws {
    try Language.$scoped.withValue(language) {
        for isHungry in [false, true] {
            let town = PortTown.islandGame()
            town.addHomeStore()
            let house = town.addCitizens(at: TileCoordinate(x: 17, y: 5), isFed: !isHungry)
            if isHungry {
                town.session.world.populations[house]?.recordConsumption(of: .food, short: true)
            } else {
                town.session.world.populations[house]?.tier = .merchants
                for good in HouseTier.merchants.needs(in: town.session.world.culture) where good != .beer {
                    town.session.world.populations[house]?.addStock(good, amount: 60)
                }
                town.session.world.populations[house]?.setShort(.beer, true)
            }
            town.step()
            town.session.showsPhonePanels = true
            town.session.selectedTile = TileCoordinate(x: 17, y: 5)
            let phone = CalloutPhone(name: "low \(Int(height))", size: CGSize(width: 667, height: height), top: 0, side: 0, bottom: 0)
            let (record, host) = layOut(town.session, on: phone)
            keepShot(host, "low-card-\(isHungry ? "hungry" : "beer")-\(Int(height))-\(language.rawValue)")

            #expect(record.card.minY >= 0 && record.card.maxY <= height, "\(record.card)")
            #expect(record.targets.count == 2, "Details and Demolish: \(record.targets)")
            for target in record.targets {
                #expect(target.height >= 44 && target.maxY <= height + 0.5, "\(target) on \(height)")
            }
        }
    }
}
#endif

extension CalloutRecord {
    /// How far the footer's touch targets reach below the card.
    var footerReach: CGFloat {
        (targets.map(\.maxY).max() ?? card.maxY) - card.maxY
    }
}
