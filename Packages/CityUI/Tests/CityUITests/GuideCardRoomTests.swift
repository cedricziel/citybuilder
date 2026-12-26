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
}

/// SwiftUI updates a hosted view as the run loop turns.
@MainActor
private func turnRunLoop() {
    RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.01))
}
#endif
