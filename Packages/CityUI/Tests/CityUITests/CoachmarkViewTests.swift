#if canImport(AppKit)
import AppKit
import SwiftUI
import Testing
@testable import CityUI

// Spec `rendering-2_5d`: "The hint is whole at any text size". macOS does not grow its fonts with
// the text size, so a narrow offer stands in for large text.

private let narrow: CGFloat = 280

private final class Recorder {
    var frames: [CoachmarkPart: CGRect] = [:]
}

@MainActor
private func host(_ view: some View, width: CGFloat) {
    let host = NSHostingView(rootView: view.frame(width: width, height: 600))
    host.frame = CGRect(x: 0, y: 0, width: width, height: 600)
    host.layoutSubtreeIfNeeded()
}

@MainActor
private func parts(
    width: CGFloat, typeSize: DynamicTypeSize = .large, idiom: HUDIdiom = .phone
) -> [CoachmarkPart: CGRect] {
    let record = Recorder()
    host(
        CoachmarkView(idiom: idiom) {}
            .dynamicTypeSize(typeSize)
            .overlayPreferenceValue(CoachmarkParts.self) { anchors in
                GeometryReader { proxy in
                    let frames = anchors.mapValues { proxy[$0] }
                    Color.clear.onChange(of: frames, initial: true) { record.frames = frames }
                }
            },
        width: width
    )
    return record.frames
}

/// The height of the whole sentence, wrapped at `width`.
@MainActor
private func wrappedHeight(_ key: String, width: CGFloat) -> CGFloat {
    var height: CGFloat = 0
    host(
        Text(GameText.string(key)).font(.callout)
            .frame(width: width, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self, of: \.size.height) { height = $0 },
        width: width
    )
    return height
}

@MainActor
@Suite("The first-run hint's layout")
struct CoachmarkViewTests {
    @Test("the whole sentence shows where it needs more than two lines", arguments: Language.shipped)
    func wholeSentence(language: Language) throws {
        try Language.$scoped.withValue(language) {
            let text = try #require(parts(width: narrow)[.text])
            let whole = wrappedHeight("touch.buildHint", width: text.width)
            #expect(text.height >= whole - 0.5)
        }
    }

    @Test(
        "the button is at least 44 points in each direction",
        arguments: Language.shipped, [DynamicTypeSize.large, .accessibility5]
    )
    func buttonTarget(language: Language, typeSize: DynamicTypeSize) throws {
        try Language.$scoped.withValue(language) {
            let button = try #require(parts(width: narrow, typeSize: typeSize)[.button])
            #expect(button.width >= 44)
            #expect(button.height >= 44)
        }
    }

    @Test("the button keeps its whole title in a narrow place", arguments: Language.shipped)
    func buttonTitle(language: Language) throws {
        try Language.$scoped.withValue(language) {
            let roomy = try #require(parts(width: 1000)[.button])
            let tight = try #require(parts(width: narrow)[.button])
            #expect(tight.width >= roomy.width - 0.5)
        }
    }

    @Test("at accessibility sizes the button goes below the text")
    func stacked() throws {
        let frames = parts(width: 375, typeSize: .accessibility1)
        let text = try #require(frames[.text])
        let button = try #require(frames[.button])
        #expect(button.minY >= text.maxY)
    }

    @Test("at other sizes the button stays beside the text")
    func beside() throws {
        let frames = parts(width: 375, typeSize: .xxxLarge)
        let text = try #require(frames[.text])
        let button = try #require(frames[.button])
        #expect(button.minX >= text.maxX)
        #expect(button.midY > text.minY && button.midY < text.maxY + 22)
    }
}
#endif
