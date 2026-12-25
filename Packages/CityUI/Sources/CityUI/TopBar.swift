import SwiftUI

/// The top bar where the menus are a row of buttons: the status pill in the
/// middle, the menus at the trailing edge. Spec: `platform-shells` / Adaptive
/// HUD per idiom.
struct UnfoldedTopBar<Pill: View, Menus: View>: View {
    let idiom: HUDIdiom
    let pill: Pill
    let menus: Menus

    var body: some View {
        if idiom == .pad || idiom == .mac {
            WideTopBar(shrinksPillFirst: idiom == .mac) {
                pill
                menus
            }
        } else {
            HStack(alignment: .top, spacing: 8) {
                Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
                pill.fixedSize()
                menus.frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
    }
}

/// An iPad or a Mac window has no room for equal halves beside the pill, which
/// would squeeze the orders entry's word. The pill stays centred while it fits,
/// then moves left. An iPad's menus fold into More to leave it whole, then the
/// pill shrinks. A Mac's pill shrinks first, and its menus fold where it would
/// have to leave out the island's name. The name goes where More leaves no room
/// for it, and where even the smallest pill does not fit beside More, the menus
/// take a second row.
struct WideTopBar: Layout {
    static let spacing: CGFloat = 8

    var shrinksPillFirst = false

    /// `pill` and `menus` are the sizes the two take when offered a width. The
    /// menus are offered what the whole pill leaves, or on a Mac what the pill
    /// leaves that has given up all but a few letters of the island's name.
    static func frames(
        width: CGFloat, shrinksPillFirst: Bool = false,
        pill: (CGFloat?) -> CGSize, menus menuSize: (CGFloat) -> CGSize
    ) -> (pill: CGRect, menus: CGRect) {
        let ideal = pill(nil)
        let kept = shrinksPillFirst ? min(ideal.width, pill(0).width + StatusPillView.islandNameFloor) : ideal.width
        let menus = menuSize(max(width - kept - spacing, 0))
        let beside = width - menus.width - spacing
        let fitsBeside = pill(0).width <= beside
        let room = fitsBeside ? beside : width
        let size = ideal.width <= room ? ideal : pill(room)
        let centred = (width - size.width) / 2
        let x = max(0, fitsBeside ? min(centred, beside - size.width) : centred)
        return (
            CGRect(origin: CGPoint(x: x, y: 0), size: size),
            CGRect(origin: CGPoint(x: width - menus.width, y: fitsBeside ? 0 : size.height + spacing), size: menus)
        )
    }

    private func frames(width: CGFloat?, subviews: Subviews) -> (pill: CGRect, menus: CGRect) {
        let width = width ?? subviews[0].sizeThatFits(.unspecified).width + Self.spacing + subviews[1].sizeThatFits(.unspecified).width
        return Self.frames(width: width, shrinksPillFirst: shrinksPillFirst) {
            subviews[0].sizeThatFits(ProposedViewSize(width: $0, height: nil))
        } menus: {
            subviews[1].sizeThatFits(ProposedViewSize(width: $0, height: nil))
        }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
        let frames = frames(width: proposal.width, subviews: subviews)
        let both = frames.pill.union(frames.menus)
        return CGSize(width: max(proposal.width ?? 0, both.maxX - min(both.minX, 0)), height: both.maxY)
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        let frames = frames(width: bounds.width, subviews: subviews)
        for (subview, frame) in zip(subviews, [frames.pill, frames.menus]) {
            subview.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                proposal: ProposedViewSize(frame.size)
            )
        }
    }
}

/// Shows its content only where there is room to read it: a squeezed label would
/// leave slivers of letters behind. Content narrower than the minimum stays.
struct LegibleOrHidden<Content: View>: View {
    let minimumWidth: CGFloat
    @ViewBuilder let content: Content

    var body: some View {
        Threshold(minimumWidth: minimumWidth) { content }
            .clipped()
    }

    private struct Threshold: Layout {
        let minimumWidth: CGFloat

        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
            let size = subviews[0].sizeThatFits(proposal)
            guard let offered = proposal.width else { return size }
            let legible = min(minimumWidth, subviews[0].sizeThatFits(.unspecified).width)
            guard offered >= legible else { return CGSize(width: 0, height: size.height) }
            // Truncated text is narrower than it was offered. A row that then offers only that much would drop it.
            return CGSize(width: max(size.width, legible), height: size.height)
        }

        func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
            subviews[0].place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
        }
    }
}
