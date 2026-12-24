import SwiftUI

/// A scrolling form with a footer: the footer follows the form while both fit
/// and holds the bottom edge once they don't, so only the form scrolls.
/// Takes exactly two subviews, the scroll view and the footer.
struct PinnedFooterLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
        let (form, footer) = idealSizes(width: proposal.width, subviews: subviews)
        let height = proposal.height.flatMap { $0.isFinite ? max($0, footer.height) : nil }
        return CGSize(width: proposal.width ?? max(form.width, footer.width), height: height ?? form.height + footer.height)
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        let (form, footer) = idealSizes(width: bounds.width, subviews: subviews)
        let formHeight = min(form.height, max(0, bounds.height - footer.height))
        subviews[0].place(at: bounds.origin, proposal: ProposedViewSize(width: bounds.width, height: formHeight))
        subviews[1].place(
            at: CGPoint(x: bounds.minX, y: bounds.minY + formHeight),
            proposal: ProposedViewSize(width: bounds.width, height: footer.height)
        )
    }

    /// A scroll view asked for no particular height answers with its content's.
    private func idealSizes(width: CGFloat?, subviews: Subviews) -> (form: CGSize, footer: CGSize) {
        let ideal = ProposedViewSize(width: width, height: nil)
        return (subviews[0].sizeThatFits(ideal), subviews[1].sizeThatFits(ideal))
    }
}
