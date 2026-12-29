#if canImport(AppKit)
import AppKit
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// Spec `platform-shells`: "Line and button stay in sight on a low screen".

/// The smallest phone, upright and on its side.
private let phones = [CalloutPhone.all[0], CalloutPhone.all[3]]

private final class Record {
    var parts: [CalloutPart: CGRect] = [:]
    var card = CGRect.zero
}

/// The offer's card on `phone`, laid out until it rests.
@MainActor
private func layOut(
    _ session: GameSession, on phone: CalloutPhone, typeSize: DynamicTypeSize = .large
) -> (Record, NSHostingView<AnyView>) {
    let record = Record()
    let layout = HUDLayout.make(size: phone.size, idiom: .phone)
    let safe = CGSize(width: phone.size.width, height: phone.size.height - phone.top - phone.bottom)
    let view = InspectorCalloutView(
        session: session, viewModel: session.inspector, tile: session.selectedTile ?? TileCoordinate(x: 0, y: 0),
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
    .environment(\.calloutTouchMinimum, 44)
    .environment(\.dynamicTypeSize, typeSize)
    .scrollIndicators(.never)
    .frame(width: safe.width, height: safe.height)
    let host = NSHostingView(rootView: AnyView(view))
    host.frame = CGRect(origin: .zero, size: phone.size)
    host.additionalSafeAreaInsets = phone.insets
    let window = testWindow(contentRect: host.frame)
    window.contentView = host
    var before = CGRect.zero
    for turn in 0 ..< 40 {
        host.layoutSubtreeIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.03))
        if turn > 4, record.card == before { break }
        before = record.card
    }
    return (record, host)
}

@MainActor
@Test("scenario: the button is in sight on a small iPhone", .closesWindows, arguments: phones, Language.shipped)
func scenarioTheButtonIsInSight(phone: CalloutPhone, language: Language) throws {
    try Language.$scoped.withValue(language) {
        let game = try SettlingGame()
        try game.tap(game.first)
        game.session.cameraGlide = nil
        let (record, host) = layOut(game.session, on: phone)
        keepShot(host, "offer-\(phone.name)-\(language.rawValue)")

        let screen = CGRect(x: 0, y: 0, width: phone.size.width, height: phone.size.height - phone.top)
        let button = try #require(record.parts[.action], "no button")
        #expect(screen.contains(record.card), "\(record.card)")
        #expect(record.card.insetBy(dx: -0.5, dy: -0.5).contains(button), "\(button) in \(record.card)")
        #expect(button.height >= PortButtonStyle.minHeight)
    }
}

@MainActor
@Test("scenario: the largest text", .closesWindows, arguments: phones)
func scenarioTheLargestText(phone: CalloutPhone) throws {
    try Language.$scoped.withValue(.de) {
        let game = try SettlingGame()
        try game.tap(game.first)
        game.session.cameraGlide = nil
        let (record, host) = layOut(game.session, on: phone, typeSize: .accessibility5)
        keepShot(host, "offer-\(phone.name)-largest")

        let button = try #require(record.parts[.action], "no button")
        #expect(record.card.insetBy(dx: -0.5, dy: -0.5).contains(button), "\(button) in \(record.card)")
        #expect(record.card.maxY <= phone.size.height - phone.top, "\(record.card)")
    }
}

@MainActor
@Test("on a low screen the goal card makes way for an island's card")
func theGoalCardMakesWay() throws {
    let game = try SettlingGame()
    let sideways = HUDLayout.make(size: phones[1].size, idiom: .phone)
    #expect(!game.session.guideMakesWay(for: sideways))
    try game.tap(game.first)
    #expect(game.session.guideMakesWay(for: sideways))
    #expect(!game.session.guideMakesWay(for: HUDLayout.make(size: phones[0].size, idiom: .phone)))
}

/// `KEEP_CARD_SHOTS=<folder>` writes what the test laid out, to look at.
@MainActor
private func keepShot(_ host: NSHostingView<AnyView>, _ name: String) {
    guard let folder = ProcessInfo.processInfo.environment["KEEP_CARD_SHOTS"],
          let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds)
    else { return }
    host.cacheDisplay(in: host.bounds, to: bitmap)
    try? bitmap.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: folder).appendingPathComponent("\(name).png"))
}
#endif
