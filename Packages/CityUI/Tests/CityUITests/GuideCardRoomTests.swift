#if canImport(AppKit)
import AppKit
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// The opened guide card where room is short or the text large. Spec: `platform-shells` /
// First-hour guide. macOS does not grow its fonts with the text size, so the heading is
// measured with an iPhone's largest headline.

private final class Record {
    var words: [CGRect] = []
    var controls: CGFloat = 0
    var card: CGRect?
}

private let headline: CGFloat = 53

/// A town that has had merchants, so the next age is its goal.
private func pastMerchants(age: Age) -> World {
    var world = knowsTheBasics(age: age)
    var season = SeasonStatistics()
    season.residents = [.merchants: 12]
    world.statistics.close(season)
    return world
}

/// One town for each heading the next goal has.
private func towns() -> [World] {
    [
        knowsTheBasics(), knowsTheBasics(age: .antiquity),
        pastMerchants(age: .medieval), pastMerchants(age: .renaissance), pastMerchants(age: .industrial)
    ]
}

/// The frames of the heading's words on a phone's opened card.
@MainActor
private func words(of card: GuideCard, font: Font) -> [CGRect] {
    let record = Record()
    let hud = HUDViewModel()
    hud.expandFirstSteps()
    let view = FirstStepsCardView(
        guide: card, layout: HUDLayout.make(size: CGSize(width: 375, height: 667), idiom: .phone),
        hud: hud, onExpand: {}, onRow: { _ in }, onFold: {}, headingFont: font
    )
    .overlayPreferenceValue(GuideHeadingWords.self) { anchors in
        GeometryReader { proxy in
            let frames = anchors.map { proxy[$0] }
            Color.clear.onChange(of: frames, initial: true) { record.words = frames }
        }
    }
    let host = NSHostingView(rootView: view)
    host.frame = CGRect(x: 0, y: 0, width: FirstStepsCardView.width, height: 2000)
    host.layoutSubtreeIfNeeded()
    return record.words
}

@MainActor
@Suite("The guide card's room")
struct GuideCardRoomTests {
    @Test("no word of the heading is split at the largest text", arguments: Language.shipped)
    func wordsStayWhole(language: Language) throws {
        try Language.$scoped.withValue(language) {
            let font = NSFont.systemFont(ofSize: headline, weight: .semibold)
            let column = FirstStepsCardView.width - 2 * 14
            let cards = towns().compactMap { GameSession(world: $0).guideCard }
            #expect(Set(cards.map(\.title)).count == 5, "\(cards.map(\.title))")
            for card in cards {
                let titleWords = card.title.split(separator: " ").map(String.init)
                let frames = words(of: card, font: .system(size: headline, weight: .semibold))
                try #require(frames.count == titleWords.count, "\(card.title)")
                for (word, frame) in zip(titleWords, frames) {
                    let ideal = (word as NSString).size(withAttributes: [.font: font]).width
                    #expect(frame.minX >= 0 && frame.maxX <= FirstStepsCardView.width, "\(word): \(frame)")
                    #expect(frame.width >= min(ideal, column) - 1, "\(word) has \(frame.width) of \(ideal)")
                    #expect(frame.height <= (font.ascender - font.descender) * 1.2, "\(word): \(frame)")
                }
            }
        }
    }

    @Test("at the usual text size the heading leaves the fold button its place", arguments: Language.shipped)
    func buttonStaysBeside(language: Language) throws {
        try Language.$scoped.withValue(language) {
            for world in towns() {
                let card = try #require(GameSession(world: world).guideCard)
                let frames = words(of: card, font: .headline)
                try #require(!frames.isEmpty)
                let button = FirstStepsCardView.width - 14 + 8 - FirstStepsCardView.foldTarget
                #expect(frames.allSatisfy { $0.maxX <= button }, "\(card.title): \(frames)")
            }
        }
    }

    @Test("VoiceOver finds the fold button at the card's edge, where it is drawn")
    func foldButtonIsReportedInItsPlace() throws {
        let hud = HUDViewModel()
        hud.expandFirstSteps()
        let card = try #require(GameSession(world: World.newGame(layout: .singleIsland, seed: 0)).guideCard)
        let view = FirstStepsCardView(
            guide: card, layout: HUDLayout.make(size: CGSize(width: 375, height: 667), idiom: .phone),
            hud: hud, onExpand: {}, onRow: { _ in }, onFold: {}
        )
        let host = NSHostingView(rootView: view)
        host.frame = CGRect(x: 0, y: 0, width: FirstStepsCardView.width, height: 800)
        let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        defer { window.close() }
        // SwiftUI builds its accessibility tree only once something asks for it.
        askForAccessibility(true)
        defer { askForAccessibility(false) }

        let name = GameText.string("firstSteps.collapse")
        var button: NSRect?
        let deadline = ContinuousClock.now + .seconds(30)
        while button == nil, ContinuousClock.now < deadline {
            host.layoutSubtreeIfNeeded()
            turnRunLoop()
            button = accessibilityFrame(labelled: name, in: host)
        }

        let right = try #require(button).maxX - window.frame.minX
        // The target reaches 8 points into the card's 14 of padding.
        #expect(abs(right - (FirstStepsCardView.width - 14 + 8)) <= 1, "ends at \(right)")
    }

    @Test("the open card ends above the controls along the bottom")
    func endsAboveTheControls() async throws {
        let session = GameSession(world: World.newGame(layout: .singleIsland, seed: 0))
        session.hud.expandFirstSteps()
        #expect(session.guideCard != nil)
        let size = CGSize(width: 375, height: 420)
        let record = Record()
        let view = CityRootView(session: session, pauseMenu: nil) { EmptyView() }
            .onPreferenceChange(BottomControlsHeightKey.self) { record.controls = $0 }
            .frame(width: size.width, height: size.height)
            .overlayPreferenceValue(GuideCardBounds.self) { anchor in
                GeometryReader { proxy in
                    let frame = anchor.map { proxy[$0] }
                    Color.clear.onChange(of: frame, initial: true) { record.card = frame }
                }
            }
        let host = NSHostingView(rootView: view)
        host.frame = CGRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        defer { window.close() }
        let margin = HUDLayout.make(size: size, idiom: HUDMetrics.idiom).margin
        func endsAbove() -> Bool {
            guard let card = record.card, record.controls > 0 else { return false }
            return card.height > 0 && card.maxY <= size.height - margin - record.controls
        }
        // The HUD settles over several passes, and a loaded runner takes long for them.
        let deadline = ContinuousClock.now + .seconds(30)
        while !endsAbove(), ContinuousClock.now < deadline {
            host.layoutSubtreeIfNeeded()
            turnRunLoop()
            try await Task.sleep(for: .milliseconds(10))
        }

        let card = try #require(record.card)
        #expect(record.controls > 0)
        #expect(endsAbove(), "\(card) over controls of \(record.controls)")
    }

    @Test("scenario: a banner that takes the card off the HUD leaves its place dead")
    func coversTheCardsPlace() async throws {
        let session = GameSession(world: World.newGame(layout: .singleIsland, seed: 0))
        session.hud.expandFirstSteps()
        let size = CGSize(width: 375, height: 420)
        let record = Record()
        let view = CityRootView(session: session, pauseMenu: nil) { EmptyView() }
            .frame(width: size.width, height: size.height)
            .overlayPreferenceValue(GuideCardBounds.self) { anchor in
                GeometryReader { proxy in
                    let frame = anchor.map { proxy[$0] }
                    Color.clear.onChange(of: frame, initial: true) { record.card = frame ?? record.card }
                }
            }
        let host = NSHostingView(rootView: view)
        host.frame = CGRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        defer { window.close() }
        func turn(until done: () -> Bool) async throws {
            let deadline = ContinuousClock.now + .seconds(30)
            while !done(), ContinuousClock.now < deadline {
                host.layoutSubtreeIfNeeded()
                turnRunLoop()
                try await Task.sleep(for: .milliseconds(10))
            }
        }

        try await turn { record.card != nil }
        let card = try #require(record.card)
        session.show(SessionBanner(
            title: GameText.string("banner.order.lapsed.title.crown"),
            description: GameText.string("banner.order.lapsed.text")
        ))
        try await turn { !session.hud.guideShield.spots.isEmpty }

        let spot = try #require(session.hud.guideShield.spots.first)
        #expect(spot.contains(CGPoint(x: card.midX, y: card.midY)), "\(spot) not over the card at \(card)")
    }
}

/// What an assistive app sets on a running app.
@MainActor
private func askForAccessibility(_ isAsked: Bool) {
    // By its selector: the method is deprecated, and nothing has taken its place.
    NSApplication.shared.perform(
        NSSelectorFromString("accessibilitySetValue:forAttribute:"),
        with: NSNumber(value: isAsked), with: "AXEnhancedUserInterface"
    )
}

/// The frame VoiceOver is told for the element labelled `label`, in screen coordinates.
@MainActor
private func accessibilityFrame(labelled label: String, in element: Any) -> NSRect? {
    guard let element = element as? NSObject else { return nil }
    let name = element.value(forKey: "accessibilityLabel") as? String
    if name == label, let frame = element.value(forKey: "accessibilityFrame") as? NSValue {
        return frame.rectValue
    }
    let children = element.value(forKey: "accessibilityChildren") as? [Any] ?? []
    return children.lazy.compactMap { accessibilityFrame(labelled: label, in: $0) }.first
}

/// SwiftUI updates a hosted view as the run loop turns.
@MainActor
private func turnRunLoop() {
    RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.01))
}
#endif
