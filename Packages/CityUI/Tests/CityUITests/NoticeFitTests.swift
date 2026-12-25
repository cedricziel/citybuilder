#if canImport(AppKit)
import SwiftUI
import Testing
@testable import CityUI

/// A notice on an upright iPhone while First steps shows. Spec: `platform-shells` /
/// Notices keep their width beside First steps.
@MainActor
struct NoticeFitTests {
    /// iPhone SE, 17 and Pro Max, upright.
    private nonisolated static let screens = [
        CGSize(width: 375, height: 667), CGSize(width: 402, height: 874), CGSize(width: 440, height: 956)
    ]

    private final class Probe {
        var frames: [String: CGRect] = [:]

        func record(_ name: String, _ proxy: GeometryProxy) -> Color {
            frames[name] = proxy.frame(in: .named("room"))
            return .clear
        }
    }

    private func layout(_ screen: CGSize) -> HUDLayout {
        HUDLayout.make(size: screen, idiom: .phone)
    }

    private var lapsedOffer: SessionBanner {
        SessionBanner(
            title: GameText.string("banner.order.lapsed.title.crown"),
            description: GameText.string("banner.order.lapsed.text")
        )
    }

    private func guideView(_ screen: CGSize, expanded: Bool) -> FirstStepsCardView {
        let hud = HUDViewModel()
        if expanded { hud.expandFirstSteps() }
        return FirstStepsCardView(
            guide: .firstSteps(FirstStepsGuide(met: [], ledger: FirstStepsLedger(tax: 52, upkeep: 22))),
            layout: layout(screen), hud: hud, onExpand: {}, onStep: { _ in }, onFold: {}
        )
    }

    /// The frames of the card and the notice, in `room` points above the thumb bar.
    private func frames(screen: CGSize, expanded: Bool, room: CGFloat, hasNotice: Bool = true) -> [String: CGRect] {
        let probe = Probe()
        let width = screen.width - layout(screen).margin * 2
        let view = NoticeUnderGuide(hasNotice: hasNotice) { showsGuide in
            HStack {
                Spacer(minLength: 0)
                if showsGuide {
                    guideView(screen, expanded: expanded)
                        .background(GeometryReader { probe.record("guide", $0) })
                }
            }
        } notice: {
            SessionBannerView(banner: hasNotice ? lapsedOffer : nil)
                .background(GeometryReader { probe.record("notice", $0) })
        }
        let host = NSHostingView(rootView: VStack(spacing: 0) {
            view
            Spacer(minLength: 0)
        }
        .frame(width: width, height: room)
        .coordinateSpace(name: "room"))
        host.frame = CGRect(x: 0, y: 0, width: width, height: room)
        host.layoutSubtreeIfNeeded()
        return probe.frames
    }

    private func height(of view: some View, width: CGFloat) -> CGFloat {
        NSHostingView(rootView: view.frame(width: width).fixedSize(horizontal: false, vertical: true)).fittingSize.height
    }

    /// The notice with the whole HUD to itself.
    private func normalWidth(_ screen: CGSize) throws -> CGFloat {
        let probe = Probe()
        let width = screen.width - layout(screen).margin * 2
        let host = NSHostingView(rootView: SessionBannerView(banner: lapsedOffer)
            .background(GeometryReader { probe.record("notice", $0) })
            .frame(width: width, height: 300)
            .coordinateSpace(name: "room"))
        host.frame = CGRect(x: 0, y: 0, width: width, height: 300)
        host.layoutSubtreeIfNeeded()
        return try #require(probe.frames["notice"]).width
    }

    @Test("scenario: a notice goes under the open card at its normal width", arguments: screens, [Language.en, .de])
    func underTheCard(screen: CGSize, language: Language) throws {
        try Language.$scoped.withValue(language) {
            for expanded in [true, false] {
                let shown = frames(screen: screen, expanded: expanded, room: 900)
                let guide = try #require(shown["guide"])
                let notice = try #require(shown["notice"])
                #expect(try notice.width == normalWidth(screen))
                #expect(notice.width > SessionBannerLayout.minWidth)
                #expect(notice.minY >= guide.maxY)
                #expect(notice.minY - guide.maxY <= 16, "right under it, not down by the thumb bar")
            }
        }
    }

    @Test("scenario: a notice takes the card's place without room for both", arguments: screens, [Language.en, .de])
    func takesTheCardsPlace(screen: CGSize, language: Language) throws {
        try Language.$scoped.withValue(language) {
            let width = screen.width - 16
            let card = height(of: guideView(screen, expanded: true), width: width)
            let notice = height(of: SessionBannerView(banner: lapsedOffer), width: width)
            // Either fits alone, not both.
            let room = card + notice - 1
            let shown = frames(screen: screen, expanded: true, room: room)
            #expect(shown["guide"] == nil)
            let frame = try #require(shown["notice"])
            #expect(try frame.width == normalWidth(screen))
            #expect(frame.minY <= 8, "at the top, where the card was")
            #expect(frame.maxY <= room)
        }
    }

    @Test("without a notice a card too tall for the screen stays", arguments: screens)
    func staysWithoutANotice(screen: CGSize) throws {
        let guide = try #require(frames(screen: screen, expanded: true, room: 200, hasNotice: false)["guide"])
        #expect(guide.height <= 200)
    }

    @Test("an open card leaves no room for a notice beside it", arguments: screens)
    func openCardTakesItsRealWidth(screen: CGSize) {
        let width = MinimapLayout.trayColumnWidth(
            hudWidth: screen.width - 16, layout: layout(screen), showsMinimap: false,
            showsFirstSteps: true, isFirstStepsExpanded: true
        )
        #expect(width == screen.width - 16 - 308)
        #expect(!SessionBannerLayout.fitsColumn(width: width))
    }

    @Test("only an upright iPhone with First steps puts the notice under it", arguments: screens)
    func whereTheNoticeGoesUnder(screen: CGSize) {
        #expect(SessionBannerLayout.goesUnderGuide(layout: layout(screen), showsFirstSteps: true))
        #expect(!SessionBannerLayout.goesUnderGuide(layout: layout(screen), showsFirstSteps: false))
        let landscape = layout(CGSize(width: screen.height, height: screen.width))
        #expect(!SessionBannerLayout.goesUnderGuide(layout: landscape, showsFirstSteps: true))
        let pad = HUDLayout.make(size: CGSize(width: 834, height: 1210), idiom: .pad)
        #expect(!SessionBannerLayout.goesUnderGuide(layout: pad, showsFirstSteps: true))
    }
}
#endif
