#if canImport(AppKit)
import AppKit
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// Spec `platform-shells` / A note warns of a hungry winter, A hungry house names winter: whole on a
// 320 point screen. macOS does not grow its fonts with the text size, so the card's largest text is
// measured with an iPhone's point sizes.

private let screen = CGSize(width: 320, height: 568)
private let houseTile = TileCoordinate(x: 4, y: 8)

private final class Record {
    var banner: [BannerPart: CGRect] = [:]
    var callout: [CalloutPart: CGRect] = [:]
    var card = CGRect.zero
}

/// The height `view` takes when it wraps at `width` and nothing cuts it.
@MainActor
private func wrappedHeight(_ view: some View, width: CGFloat) -> CGFloat {
    NSHostingView(rootView: view.frame(width: width, alignment: .leading).fixedSize(horizontal: false, vertical: true))
        .fittingSize.height
}

/// The card for no farm, one and many, with long figures.
@MainActor
private func winterNotes() -> [SailingNote] {
    [
        GameText.string("note.winter.text.none", 148),
        GameText.string("note.winter.text.one", 12, 148),
        GameText.string("note.winter.text.many", 12, 148, 296)
    ].map { SailingNote(kind: .winter, title: GameText.string("note.winter.title"), text: $0) }
}

@MainActor
private func parts(of note: SailingNote, width: CGFloat, typeSize: DynamicTypeSize) -> [BannerPart: CGRect] {
    let record = Record()
    let view = SailingNoteView(note: note, onAccept: {}, onDismiss: {})
        .dynamicTypeSize(typeSize)
        .overlayPreferenceValue(BannerParts.self) { anchors in
            GeometryReader { proxy in
                let frames = anchors.mapValues { proxy[$0] }
                Color.clear.onChange(of: frames, initial: true) { record.banner = frames }
            }
        }
    let host = NSHostingView(rootView: view.frame(width: width, height: 600))
    host.frame = CGRect(x: 0, y: 0, width: width, height: 600)
    host.layoutSubtreeIfNeeded()
    return record.banner
}

/// The card of a house with `problem` on the small screen, laid out until it rests.
@MainActor
private func callout(problem: String, typeSize: DynamicTypeSize) -> Record {
    var world = roadGapWorld()
    inject(.house, houseTile.x, houseTile.y, in: &world)
    world.tick()
    let record = Record()
    let view = InspectorCalloutView(
        session: session(inspecting: world, at: houseTile),
        viewModel: InspectorViewModel(title: BuildTool.place(.house).displayName, problem: problem), tile: houseTile,
        layout: HUDLayout.make(size: screen, idiom: .phone), showsMinimap: true, isExpanded: .constant(false)
    )
    .dynamicTypeSize(typeSize)
    .overlayPreferenceValue(CalloutPartsKey.self) { anchors in
        GeometryReader { proxy in
            let frames = anchors.mapValues { proxy[$0] }
            Color.clear.onChange(of: frames, initial: true) { record.callout = frames }
        }
    }
    .overlayPreferenceValue(CalloutCardFrame.self) { anchor in
        GeometryReader { proxy in
            let card = anchor.map { proxy[$0] } ?? .zero
            Color.clear.onChange(of: card, initial: true) { record.card = card }
        }
    }
    .environment(\.calloutTouchMinimum, 44)
    .scrollIndicators(.never)
    .frame(width: screen.width, height: screen.height)
    let host = NSHostingView(rootView: view)
    host.frame = CGRect(origin: .zero, size: screen)
    let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = host
    var before: [CalloutPart: CGRect] = [:]
    for turn in 0 ..< 40 {
        host.layoutSubtreeIfNeeded()
        RunLoop.current.run(until: Date().addingTimeInterval(0.03))
        if turn > 4, record.callout == before { break }
        before = record.callout
    }
    return record
}

@MainActor
@Suite("Winter's words on a small phone")
struct WinterSmallPhoneTests {
    @Test(
        "the winter card's words are whole",
        arguments: Language.shipped, [DynamicTypeSize.large, .accessibility5]
    )
    func card(language: Language, typeSize: DynamicTypeSize) throws {
        try Language.$scoped.withValue(language) {
            for note in winterNotes() {
                // 24 points outside the card on each side of a 320 or 375 point screen.
                for width: CGFloat in [272, 327] {
                    let frames = parts(of: note, width: width, typeSize: typeSize)
                    let card = try #require(frames[.card])
                    let title = try #require(frames[.title])
                    let text = try #require(frames[.text])
                    #expect(card.width <= width + 0.5)
                    #expect(card.contains(title) && card.contains(text))
                    let wholeTitle = wrappedHeight(Text(note.title).font(Parchment.title()), width: title.width + 0.5)
                    #expect(title.height >= wholeTitle - 0.5)
                    let wholeText = wrappedHeight(Text(note.text).font(.subheadline), width: text.width + 0.5)
                    #expect(text.height >= wholeText - 0.5)
                }
            }
        }
    }

    /// The card takes text up to accessibility 1: headline 28 pt, subheadline 25 pt.
    @Test("the winter card fits a small phone at the largest text it takes", arguments: Language.shipped)
    func largestText(language: Language) {
        Language.$scoped.withValue(language) {
            func height(_ text: String, _ font: NSFont, width: CGFloat) -> CGFloat {
                (text as NSString).boundingRect(
                    with: NSSize(width: width, height: .greatestFiniteMagnitude),
                    options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: [.font: font]
                ).height
            }
            // 24 points outside the card and 12 inside it on each side; icon and cross flank the title.
            let column = screen.width - 2 * 24 - 2 * 12
            for note in winterNotes() {
                let card = height(note.title, .systemFont(ofSize: 28, weight: .bold), width: column - 34 - 8 - 36)
                    + height(note.text, .systemFont(ofSize: 25), width: column) + 4 + 8 + 44 + 24
                // An upright small iPhone: 667 points, less the top row and the thumb bar.
                #expect(card <= 667 - 160)
            }
        }
    }

    @Test(
        "the winter reason is whole on a house's card",
        arguments: Language.shipped, [DynamicTypeSize.large, .accessibility5]
    )
    func reason(language: Language, typeSize: DynamicTypeSize) throws {
        try Language.$scoped.withValue(language) {
            let problem = GameText.string("problem.shortWinter")
            let record = callout(problem: problem, typeSize: typeSize)
            let notice = try #require(record.callout[.notice])
            #expect(record.card.minX >= 0 && record.card.maxX <= screen.width)
            let whole = wrappedHeight(ProblemAlert(text: problem).dynamicTypeSize(typeSize), width: notice.width)
            // In the card's window the alert rounds a point lower than alone; a cut line is about 13.
            #expect(notice.height >= whole - 2)
        }
    }
}
#endif
