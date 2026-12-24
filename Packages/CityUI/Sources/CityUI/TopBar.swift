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
            WideTopBar {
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
/// would squeeze the orders entry's word. The menus keep their natural width;
/// the pill stays centred while it fits, then moves left, then shrinks. Where
/// even the smallest pill does not fit beside them, as on an iPad mini with
/// every button showing, the menus take a second row.
struct WideTopBar: Layout {
    static let spacing: CGFloat = 8

    /// `pill` is the size the pill takes when offered a width.
    static func frames(width: CGFloat, menus: CGSize, pill: (CGFloat?) -> CGSize) -> (pill: CGRect, menus: CGRect) {
        let beside = width - menus.width - spacing
        let fitsBeside = pill(0).width <= beside
        let room = fitsBeside ? beside : width
        let ideal = pill(nil)
        let size = ideal.width <= room ? ideal : pill(room)
        let centred = (width - size.width) / 2
        let x = max(0, fitsBeside ? min(centred, beside - size.width) : centred)
        return (
            CGRect(origin: CGPoint(x: x, y: 0), size: size),
            CGRect(origin: CGPoint(x: width - menus.width, y: fitsBeside ? 0 : size.height + spacing), size: menus)
        )
    }

    private func frames(width: CGFloat?, subviews: Subviews) -> (pill: CGRect, menus: CGRect) {
        let menus = subviews[1].sizeThatFits(.unspecified)
        return Self.frames(width: width ?? subviews[0].sizeThatFits(.unspecified).width + Self.spacing + menus.width, menus: menus) {
            subviews[0].sizeThatFits(ProposedViewSize(width: $0, height: nil))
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
            guard let offered = proposal.width,
                  offered < min(minimumWidth, subviews[0].sizeThatFits(.unspecified).width)
            else { return size }
            return CGSize(width: 0, height: size.height)
        }

        func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
            subviews[0].place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
        }
    }
}
