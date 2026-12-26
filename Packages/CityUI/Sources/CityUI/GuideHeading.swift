import SwiftUI

/// A guide card's heading: the title, how many steps are done, and the fold button. No word of the
/// title is split, however large the text.
struct GuideHeading<Fold: View>: View {
    let title: String
    let count: String
    let font: Font
    @ViewBuilder let fold: Fold

    var body: some View {
        GuideHeadingLayout {
            ForEach(Array(title.split(separator: " ").enumerated()), id: \.offset) { _, word in
                Text(word)
                    .font(font)
                    // A word wider than the card shrinks instead of breaking.
                    .hudOneLine(minimumScale: 0.4)
                    .anchorPreference(key: GuideHeadingWords.self, value: .bounds) { [$0] }
            }
            countText
            fold
        }
        // VoiceOver reads a title, not one word after another.
        .accessibilityRepresentation {
            HStack {
                Text(title).accessibilityAddTraits(.isHeader)
                countText
                // The button stands at the card's edge, and VoiceOver is told so.
                Spacer(minLength: 0)
                fold
            }
        }
    }

    private var countText: some View {
        Text(verbatim: count)
            .font(.system(.subheadline, design: .monospaced))
            .foregroundStyle(.secondary)
    }
}

/// The bounds of the heading's words, which a test measures.
struct GuideHeadingWords: PreferenceKey {
    static let defaultValue: [Anchor<CGRect>] = []

    static func reduce(value: inout [Anchor<CGRect>], nextValue: () -> [Anchor<CGRect>]) {
        value += nextValue()
    }
}

/// Takes the words, then the count and the fold button. The words wrap beside those two while the
/// longest of them fits there; else they take the whole width, and the two stand below.
private struct GuideHeadingLayout: Layout {
    private static let gap: CGFloat = 8
    /// A space between words, as a share of the line's height.
    private static let space: CGFloat = 0.22

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
        arrange(subviews, width: proposal.width ?? .infinity).size
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        for (subview, frame) in zip(subviews, arrange(subviews, width: bounds.width).frames) {
            subview.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                proposal: ProposedViewSize(frame.size)
            )
        }
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> (size: CGSize, frames: [CGRect]) {
        let words = subviews.dropLast(2)
        let count = subviews[subviews.count - 2].sizeThatFits(.unspecified)
        let fold = subviews[subviews.count - 1].sizeThatFits(.unspecified)
        let ideals = words.map { $0.sizeThatFits(.unspecified) }
        let beside = width - count.width - fold.width - Self.gap
        let isBeside = (ideals.map(\.width).max() ?? 0) <= beside
        let column = isBeside ? beside : width

        var frames: [CGRect] = []
        var end: CGFloat = 0
        var top: CGFloat = 0
        var line: CGFloat = 0
        var widest: CGFloat = 0
        for (word, ideal) in zip(words, ideals) {
            let size = ideal.width <= column ? ideal : word.sizeThatFits(ProposedViewSize(width: column, height: nil))
            var start = end > 0 ? end + line * Self.space : 0
            if end > 0, start + size.width > column {
                top += line
                line = 0
                start = 0
            }
            frames.append(CGRect(origin: CGPoint(x: start, y: top), size: size))
            end = start + size.width
            line = max(line, size.height)
            widest = max(widest, end)
        }

        let title = top + line
        let row = max(count.height, fold.height)
        let height = isBeside ? max(title, row) : title + row
        let countX = isBeside ? widest + Self.gap : 0
        // Beside the words, count and button are centred on them; else they share a row below.
        let middle = isBeside ? height / 2 : title + row / 2
        if isBeside { frames = frames.map { $0.offsetBy(dx: 0, dy: (height - title) / 2) } }
        let right = width.isFinite ? width : countX + count.width + Self.gap + fold.width
        frames.append(CGRect(origin: CGPoint(x: countX, y: middle - count.height / 2), size: count))
        frames.append(CGRect(origin: CGPoint(x: right - fold.width, y: middle - fold.height / 2), size: fold))
        return (CGSize(width: right, height: height), frames)
    }
}
