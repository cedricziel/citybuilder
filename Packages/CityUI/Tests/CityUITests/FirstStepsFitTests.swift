#if canImport(AppKit)
import CityCore
import SwiftUI
import Testing
@testable import CityUI

/// The first-steps card on a short or narrow screen. Spec: `platform-shells` /
/// First-hour guide.
@MainActor
struct FirstStepsFitTests {
    private final class Probe {
        var width: CGFloat = 0
        var height: CGFloat = 0

        func record(_ proxy: GeometryProxy) -> Color {
            width = proxy.size.width
            height = proxy.size.height
            return .clear
        }
    }

    private struct Card {
        let height: CGFloat
        /// The height of what the card scrolls, if it does.
        let scrolled: CGFloat?
    }

    private func openedCard(room: CGFloat) -> Card {
        let hud = HUDViewModel()
        hud.expandFirstSteps()
        let probe = Probe()
        let card = FirstStepsCardView(
            guide: .firstSteps(FirstStepsGuide(met: [], ledger: FirstStepsLedger(tax: 52, upkeep: 22))),
            layout: HUDLayout.make(size: CGSize(width: 750, height: 381), idiom: .phone),
            hud: hud, onExpand: {}, onStep: { _ in }, onFold: {}
        )
        let host = NSHostingView(rootView: VStack(spacing: 0) {
            card.background(GeometryReader(content: probe.record))
            Spacer(minLength: 0)
        })
        host.frame = CGRect(x: 0, y: 0, width: FirstStepsCardView.width, height: room)
        // A scroll view sizes its content only in a window, after a turn of the run loop.
        let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        defer { window.close() }
        host.layoutSubtreeIfNeeded()
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        host.layoutSubtreeIfNeeded()
        return Card(height: probe.height, scrolled: scrollView(in: host)?.documentView?.frame.height)
    }

    @Test("the folded line keeps a negative net beside the event chip", arguments: Language.shipped)
    func foldedLineKeepsTheNet(language: Language) {
        Language.$scoped.withValue(language) {
            let layout = HUDLayout.make(size: CGSize(width: 375, height: 667), idiom: .phone)
            let line = FirstStepsCardView(
                guide: .firstSteps(FirstStepsGuide(met: [], ledger: FirstStepsLedger(tax: 0, upkeep: 36))),
                layout: layout, hud: HUDViewModel(), onExpand: {}, onStep: { _ in }, onFold: {}
            )
            let chip = EventChip(SeasonalEventOnset(event: .fire, season: .summer))
            let rowWidth = 375 - 2 * layout.margin
            let lineProbe = Probe(), chipProbe = Probe()
            let row = HUDTopRow(isGuideFolded: true) {
                EventChipView(chip: chip, layout: layout) {}
                    .background(GeometryReader(content: chipProbe.record))
                    .frame(maxWidth: .infinity)
            } right: {
                line.background(GeometryReader(content: lineProbe.record))
            }
            let host = NSHostingView(rootView: row)
            host.frame = CGRect(x: 0, y: 0, width: rowWidth, height: 200)
            host.layoutSubtreeIfNeeded()
            let whole = NSHostingController(rootView: line).sizeThatFits(in: CGSize(width: 1000, height: 200)).width
            #expect(lineProbe.width == whole, "the net dropped out")
            #expect(chipProbe.width >= EventChipLayout.minimumTapSide)
            #expect(chipProbe.width + 8 + lineProbe.width <= rowWidth)
        }
    }

    @Test("scenario: open guide scrolls on a short screen")
    func scrollsInAShortRoom() throws {
        let whole = openedCard(room: 900)
        let short = openedCard(room: 200)
        #expect(short.height <= 200)
        let scrolled = try #require(short.scrolled)
        #expect(abs(scrolled - whole.height) < 1, "every line is there to scroll to: \(scrolled) of \(whole.height)")
    }

    @Test("a card that fits does not scroll")
    func staysAsItIsWhereItFits() {
        let card = openedCard(room: 900)
        #expect(card.height < 900)
        #expect(card.scrolled == nil)
    }
}

@MainActor
func scrollView(in view: NSView) -> NSScrollView? {
    view as? NSScrollView ?? view.subviews.lazy.compactMap(scrollView).first
}

#endif
