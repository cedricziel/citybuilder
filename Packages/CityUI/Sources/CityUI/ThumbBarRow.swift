import SwiftUI

/// The thumb bar with the tray open: seven buttons where six stood. Pause and Speed keep their places and
/// width; the others share the rest, each at least as wide as its word needs. Spec: `platform-shells` /
/// Room for Decor in the iPhone's bar.
struct ThumbBarRow: Layout {
    /// Between the buttons that share the room. Pause and Speed keep the bar's usual gap.
    static let sharedSpacing: CGFloat = 4
    static let spacing: CGFloat = 8
    static let minWidth: CGFloat = 40
    /// The buttons the resting bar has, which gives Pause and Speed their width.
    static let restingCount: CGFloat = 6

    var isVertical = false

    /// Equal shares, except where a word needs more; never under its own need while the room lasts.
    static func shares(wanted: [CGFloat], available: CGFloat) -> [CGFloat] {
        let needs = wanted.map { max($0, minWidth) }
        let total = needs.reduce(0, +)
        guard total < available else {
            // Short of room, the long words give it up first: each button keeps the minimum while all can.
            let floors = minWidth * CGFloat(needs.count)
            guard available >= floors, total > floors else { return needs.map { $0 * available / total } }
            return needs.map { minWidth + ($0 - minWidth) * (available - floors) / (total - floors) }
        }
        // The widest words keep their need while they are wider than an equal share of what is left.
        var room = available
        var left = needs.count
        var level: CGFloat = 0
        for need in needs.sorted(by: >) {
            level = room / CGFloat(left)
            guard need > level else { break }
            room -= need
            left -= 1
        }
        return needs.map { max($0, level) }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
        if isVertical {
            let heights = subviews.map { $0.sizeThatFits(.init(width: proposal.width, height: nil)).height }
            let gaps = Self.sharedSpacing * CGFloat(max(0, subviews.count - 3)) + Self.spacing * 2
            return CGSize(width: proposal.width ?? 44, height: heights.reduce(0, +) + gaps)
        }
        let height = subviews.map { $0.sizeThatFits(.unspecified).height }.max() ?? 0
        return CGSize(width: proposal.width ?? 360, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        guard subviews.count > 2 else { return }
        var widths: [CGFloat] = []
        if !isVertical {
            let fixed = (bounds.width - (Self.restingCount - 1) * Self.spacing) / Self.restingCount
            let shared = subviews.dropLast(2)
            let room = bounds.width - 2 * fixed - 2 * Self.spacing - CGFloat(shared.count - 1) * Self.sharedSpacing
            widths = Self.shares(wanted: shared.map { $0.sizeThatFits(.unspecified).width }, available: room) + [fixed, fixed]
        }
        var origin = isVertical ? bounds.minY : bounds.minX
        for (index, subview) in subviews.enumerated() {
            let size = isVertical
                ? CGSize(width: bounds.width, height: subview.sizeThatFits(.init(width: bounds.width, height: nil)).height)
                : CGSize(width: widths[index], height: bounds.height)
            let point = isVertical ? CGPoint(x: bounds.minX, y: origin) : CGPoint(x: origin, y: bounds.minY)
            subview.place(at: point, proposal: ProposedViewSize(size))
            let gap = index >= subviews.count - 3 ? Self.spacing : Self.sharedSpacing
            origin += (isVertical ? size.height : size.width) + gap
        }
    }
}
