#if canImport(AppKit)
import Observation
import SwiftUI
import Testing
@testable import CityUI

/// The place of a First steps card that a notice takes off. Spec: `platform-shells` /
/// A card taken off by a banner leaves its place dead for a moment.
@MainActor
struct GuideCardShieldTests {
    private nonisolated static let width: CGFloat = 386

    @Observable
    final class Stage {
        var banner: SessionBanner?
        var shield = BarSpotShield()
        var isCardOpen = true
        @ObservationIgnored var card: CGRect?
        @ObservationIgnored var notice: CGRect?
        @ObservationIgnored var taps: [Target] = []
    }

    enum Target {
        case map, notice, bottomBar
    }

    private struct Room: View {
        @Bindable var stage: Stage
        let height: CGFloat

        var body: some View {
            NoticeUnderGuide(hasNotice: stage.banner != nil) { showsGuide in
                HStack {
                    Spacer(minLength: 0)
                    if showsGuide, stage.isCardOpen {
                        card.background(GeometryReader { proxy in
                            record(proxy.frame(in: .global), in: \.card)
                        })
                    }
                }
            } notice: {
                SessionBannerView(banner: stage.banner, onResume: { stage.taps.append(.notice) })
                    .background(GeometryReader { proxy in
                        record(proxy.frame(in: .global), in: \.notice)
                    })
            }
            .frame(width: width, height: height, alignment: .top)
            .shieldingGuideCard($stage.shield, isDue: stage.banner != nil && stage.isCardOpen)
        }

        private var card: FirstStepsCardView {
            NoticeFitTests().guideView(CGSize(width: 402, height: 874), expanded: true)
        }

        private func record(_ frame: CGRect, in path: ReferenceWritableKeyPath<Stage, CGRect?>) -> Color {
            stage[keyPath: path] = frame
            return .clear
        }
    }

    /// The room over a map that takes taps, with a bar along the bottom as the HUD has.
    private struct Screen: View {
        let stage: Stage
        let height: CGFloat

        var body: some View {
            ZStack(alignment: .top) {
                Color.green.onTapGesture { stage.taps.append(.map) }
                VStack(spacing: 0) {
                    Room(stage: stage, height: height)
                    Button { stage.taps.append(.bottomBar) } label: {
                        Color.blue.frame(width: width, height: barHeight)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private nonisolated static let barHeight: CGFloat = 60

    private func settle(_ host: NSView) {
        for _ in 0 ..< 3 {
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
        }
    }

    private func host(_ view: some View, height: CGFloat) -> NSView {
        let host = NSHostingView(rootView: view)
        host.frame = CGRect(x: 0, y: 0, width: Self.width, height: height)
        settle(host)
        return host
    }

    private func showNotice(on stage: Stage, in host: NSView) {
        stage.banner = NoticeFitTests().lapsedOffer
        settle(host)
    }

    /// The stage after a notice came into a room of `height` points.
    private func stage(height: CGFloat) -> Stage {
        let stage = Stage()
        showNotice(on: stage, in: host(Room(stage: stage, height: height), height: height))
        return stage
    }

    /// Room for the open card and nothing under it.
    private func tightHeight() throws -> CGFloat {
        let stage = Stage()
        _ = host(Room(stage: stage, height: 900), height: 900)
        return try #require(stage.card).maxY + 20
    }

    /// Lays out and lets the main actor's other tasks run, the shield's own among them, until `done`.
    private func wait(_ host: NSView, for pause: Duration = .milliseconds(50), until done: () throws -> Bool) async throws {
        let deadline = ContinuousClock.now + .seconds(60)
        repeat {
            host.layoutSubtreeIfNeeded()
            try await Task.sleep(for: pause)
        } while try !done() && ContinuousClock.now < deadline
    }

    @Test("scenario: the card's place stays dead for a moment after a notice takes it")
    func takenOff() async throws {
        let height = try tightHeight()
        let stage = Stage()
        let host = host(Room(stage: stage, height: height), height: height)
        let before = Date()
        showNotice(on: stage, in: host)
        try await wait(host) { !stage.shield.spots.isEmpty }
        let card = try #require(stage.card)
        let low = CGPoint(x: card.midX, y: card.maxY - 8)
        // Judged by the shield's own end: a slow machine gets here long after it.
        let until = stage.shield.until
        #expect(until >= before + BarSpotShield.duration && until <= Date() + BarSpotShield.duration, "for one second")
        let lastMoment = until.addingTimeInterval(-0.001)
        #expect(stage.shield.swallows(low, at: lastMoment))
        #expect(!stage.shield.swallows(low, at: until))
        #expect(!stage.shield.swallows(CGPoint(x: card.minX - 40, y: card.midY), at: lastMoment), "beside the card the map stays live")
    }

    private func click(_ point: CGPoint, in window: NSWindow) throws {
        let content = try #require(window.contentView)
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            let event = try #require(NSEvent.mouseEvent(
                with: type, location: NSPoint(x: point.x, y: content.bounds.height - point.y), modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
                eventNumber: 0, clickCount: 1, pressure: type == .leftMouseDown ? 1 : 0
            ))
            window.sendEvent(event)
        }
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
    }

    @Test("scenario: only the map loses its taps where the card stood")
    func onlyTheMap() async throws {
        let height = try tightHeight()
        let stage = Stage()
        let host = host(Screen(stage: stage, height: height), height: height + Self.barHeight)
        let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = host
        // Clicks reach only a window that is in the window list: far off every screen, and behind.
        window.setFrameOrigin(NSPoint(x: -5000, y: -5000))
        window.orderBack(nil)
        defer { window.orderOut(nil) }
        showNotice(on: stage, in: host)
        try await wait(host) { !stage.shield.spots.isEmpty }

        let card = try #require(stage.card)
        let banner = try #require(stage.notice)
        let inCardsPlace = CGPoint(x: card.midX, y: card.maxY - 8)
        #expect(banner.maxY < card.maxY - 24, "part of the card's place is bare map under the banner")
        // Keeps the shield up for the next click, however slow the machine: its second starts an hour from now.
        func hold() async throws {
            stage.shield.tap(at: Date(timeIntervalSinceNow: 3600))
            var passes = 0
            try await wait(host) {
                passes += 1
                return passes == 3
            }
        }

        try await hold()
        try click(CGPoint(x: banner.midX, y: banner.maxY - 18), in: window)
        #expect(stage.taps == [.notice], "the banner's button, which stands in the card's place")
        try click(CGPoint(x: banner.midX, y: height + Self.barHeight / 2), in: window)
        #expect(stage.taps == [.notice, .bottomBar])
        try click(CGPoint(x: 4, y: card.maxY - 8), in: window)
        #expect(stage.taps == [.notice, .bottomBar, .map], "beside the card")

        try await hold()
        try click(inCardsPlace, in: window)
        #expect(stage.taps == [.notice, .bottomBar, .map], "the card's place")
        #expect(stage.shield.until < Date() + 60, "the shield took the tap, and its second starts again")
        // Longer than that second between the tries, as a swallowed one starts it again.
        try await wait(host, for: .seconds(BarSpotShield.duration + 0.5)) {
            try click(inCardsPlace, in: window)
            return stage.taps.count > 3
        }
        #expect(stage.taps == [.notice, .bottomBar, .map, .map], "the card's place, once the second is over")
    }

    @Test("with room for both nothing is covered")
    func roomForBoth() {
        #expect(stage(height: 900).shield.spots.isEmpty)
    }

    @Test("a card folded under a banner leaves no dead place")
    func folded() {
        let stage = Stage()
        let host = host(Room(stage: stage, height: 900), height: 900)
        showNotice(on: stage, in: host)
        stage.isCardOpen = false
        settle(host)
        #expect(stage.shield.spots.isEmpty)
    }
}
#endif
