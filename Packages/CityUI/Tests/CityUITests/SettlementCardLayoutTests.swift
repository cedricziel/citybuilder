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

@MainActor
@Test("the close button leaves no empty strip under a one-line title", .closesWindows, arguments: Language.shipped)
func theCloseButtonLeavesNoStrip(language: Language) throws {
    try Language.$scoped.withValue(language) {
        let game = try SettlingGame()
        try game.tap(game.later)
        game.session.cameraGlide = nil
        let (record, host) = layOut(game.session, on: phones[0])
        keepShot(host, "later-\(language.rawValue)")

        let title = try #require(record.parts[.line("title")])
        let caption = try #require(record.parts[.line("caption")])
        let text = try #require(record.parts[.line("text")])
        let close = try #require(record.parts[.line("close")])
        #expect(abs(text.minY - caption.maxY - 8) <= 1, "\(caption) \(text)")
        #expect(close.width >= 44 && close.height >= 44, "\(close)")
        #expect(close.minY <= title.minY && close.maxY >= title.maxY, "\(close) \(title)")

        try game.tap(game.first)
        game.session.sendSettlers()
        game.session.step()
        game.session.cameraGlide = nil
        let (voyage, voyageHost) = layOut(game.session, on: phones[0])
        keepShot(voyageHost, "voyage-\(language.rawValue)")
        let heading = try #require(voyage.parts[.line("title")])
        let line = try #require(voyage.parts[.line("text")])
        let cross = try #require(voyage.parts[.line("close")])
        let button = try #require(voyage.parts[.action])
        #expect(abs(line.minY - heading.maxY - 8) <= 1, "\(heading) \(line)")
        #expect(cross.maxY <= button.minY, "\(cross) over \(button)")
        // The drawn circle stays clear of the text, level with the title's line.
        let circle = try #require(voyage.parts[.line("circle")])
        #expect(line.minY - circle.maxY >= 2, "\(circle) at \(line)")
        #expect(abs(circle.midY - heading.midY) <= 1, "\(circle) beside \(heading)")
    }
}

@MainActor
@Test("scenario: the foot on an iPhone SE on its side", .closesWindows, arguments: Language.shipped)
func scenarioTheFootIsInSight(language: Language) throws {
    try Language.$scoped.withValue(language) {
        let game = try SettlingGame(money: 5640)
        game.knowsTheBasics()
        game.session.hud.expandFirstSteps()
        let card = try #require(game.session.guideCard)
        let record = Record()
        // What the right column has left between the top row and the bar.
        let room: CGFloat = 250
        let view = FirstStepsCardView(
            guide: card, layout: HUDLayout.make(size: phones[1].size, idiom: .phone),
            hud: game.session.hud, onExpand: {}, onRow: { _ in }, onFold: {}
        )
        .overlayPreferenceValue(CalloutPartsKey.self) { anchors in
            GeometryReader { proxy in
                let parts = anchors.mapValues { proxy[$0] }
                Color.clear.onChange(of: parts, initial: true) { record.parts = parts }
            }
        }
        .overlayPreferenceValue(GuideCardBounds.self) { anchor in
            GeometryReader { proxy in
                let bounds = anchor.map { proxy[$0] } ?? .zero
                Color.clear.onChange(of: bounds, initial: true) { record.card = bounds }
            }
        }
        .frame(height: room, alignment: .top)
        let host = NSHostingView(rootView: AnyView(view))
        host.frame = CGRect(x: 0, y: 0, width: FirstStepsCardView.width, height: room)
        let window = testWindow(contentRect: host.frame)
        window.contentView = host
        for _ in 0 ..< 10 {
            host.layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.03))
        }
        keepShot(host, "goal-foot-\(language.rawValue)")

        let foot = try #require(record.parts[.line("foot")], "no foot")
        #expect(record.card.height <= room, "\(record.card)")
        #expect(record.card.insetBy(dx: -0.5, dy: -0.5).contains(foot), "\(foot) in \(record.card)")
        #expect(foot.height >= 44)
    }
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
