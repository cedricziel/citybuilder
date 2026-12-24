import SwiftUI

/// The tool strip and, after it, the undo button of a phone's or tablet's
/// landscape row. While a tool is armed the button's slot is there before the
/// button is, so the strip keeps its width, and with it its rows, when the
/// button appears. The strip stands in the middle of the row, or left of it by
/// what the slot is short of room. Spec: `platform-shells` / Tool strip.
struct StripAndUndoLayout: Layout {
    var reservesSlot: Bool

    static let spacing: CGFloat = 8
    /// The arrow with "Rückgängig", the longer of the two languages.
    static let minimumSlot: CGFloat = 130
    /// The whole sentence of a building's undo.
    static let maximumSlot: CGFloat = 300
    /// What the strip keeps where the row allows: a building with one material and the longest name on one row.
    static let stripWidth: CGFloat = 364

    static func slot(beside width: CGFloat) -> CGFloat {
        min(max(width - spacing - stripWidth, minimumSlot), maximumSlot)
    }

    private func widths(_ width: CGFloat, _ subviews: Subviews) -> (strip: CGFloat, undo: CGFloat) {
        let undo: CGFloat
        if reservesSlot {
            undo = Self.slot(beside: width)
        } else if subviews.count > 1 {
            undo = subviews[1].sizeThatFits(ProposedViewSize(width: width - Self.spacing, height: nil)).width
        } else {
            return (width, 0)
        }
        return (max(width - undo - Self.spacing, 0), undo)
    }

    /// Where the strip's middle goes. A banner alone has no glass and counts whole.
    private func center(of strip: LayoutSubview, _ proposal: ProposedViewSize, in row: CGFloat) -> CGFloat {
        let size = strip.dimensions(in: proposal)
        let drawn = size[explicit: .toolStripEdge].map { size.width - 2 * $0 } ?? size.width
        let room = proposal.width ?? row
        return min(row / 2, max(room - drawn / 2, room / 2))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
        guard let strip = subviews.first else { return .zero }
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil }
            ?? strip.sizeThatFits(.unspecified).width + Self.spacing + Self.minimumSlot
        let widths = widths(width, subviews)
        var height = strip.sizeThatFits(ProposedViewSize(width: widths.strip, height: proposal.height)).height
        if subviews.count > 1 {
            height = max(height, subviews[1].sizeThatFits(ProposedViewSize(width: widths.undo, height: nil)).height)
        }
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        guard let strip = subviews.first else { return }
        let widths = widths(bounds.width, subviews)
        let proposal = ProposedViewSize(width: widths.strip, height: nil)
        strip.place(
            at: CGPoint(x: bounds.minX + center(of: strip, proposal, in: bounds.width), y: bounds.maxY),
            anchor: .bottom, proposal: proposal
        )
        if subviews.count > 1 {
            subviews[1].place(
                at: CGPoint(x: bounds.maxX, y: bounds.maxY), anchor: .bottomTrailing,
                proposal: ProposedViewSize(width: widths.undo, height: nil)
            )
        }
    }
}
