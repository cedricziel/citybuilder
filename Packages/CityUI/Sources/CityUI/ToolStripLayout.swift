import SwiftUI

/// Whether the tool strip's material chips stand beside the name or on a row
/// of their own. Spec: `platform-shells` / Tool strip.
enum ToolStripArrangement {
    struct Plan: Equatable {
        var isStacked: Bool
        /// The width of the name's and the hint's column.
        var textWidth: CGFloat
    }

    static let spacing: CGFloat = 10
    static let artWidth: CGFloat = 32
    static let cancelWidth: CGFloat = 36
    static let separatorWidth: CGFloat = 1
    /// The strip's padding.
    static let leading: CGFloat = 10
    static let trailing: CGFloat = 6
    /// The least the name's column may get beside the chips: two lines of hint.
    static let minimumText: CGFloat = 140

    /// - Parameters:
    ///   - available: the strip's width less its padding.
    ///   - chips: the width the chips need with a six-digit stock, so that a stock
    ///     gaining a digit neither adds a row nor rewraps the hint; nil without materials.
    static func plan(available: CGFloat, title: CGFloat, hint: CGFloat, chips: CGFloat?) -> Plan {
        let base = artWidth + cancelWidth + 2 * spacing
        var isStacked = false
        var room = available - base
        if let chips {
            let besideChips = room - 2 * spacing - separatorWidth - chips
            isStacked = besideChips < max(title, minimumText)
            if !isStacked { room = besideChips }
        }
        // The reserve is for the hint's sake: it never cuts the name or the price.
        let width = max(min(max(title, hint), room), min(title, available - base))
        return Plan(isStacked: isStacked, textWidth: max(width, 0))
    }
}

enum ToolStripPart: LayoutValueKey {
    case background, art, title, hint, separator, chips, reservedChips, cancel

    static let defaultValue: ToolStripPart = .background
}

extension View {
    func toolStripPart(_ part: ToolStripPart) -> some View {
        layoutValue(key: ToolStripPart.self, value: part)
    }
}

extension HorizontalAlignment {
    private enum ToolStripEdge: AlignmentID {
        static func defaultValue(in dimensions: ViewDimensions) -> CGFloat {
            dimensions[.leading]
        }
    }

    /// Where the tool strip's glass begins when a six-digit stock fills it, so
    /// that what is placed by it stays put while the stock changes.
    static let toolStripEdge = HorizontalAlignment(ToolStripEdge.self)
}

/// Lays the strip out as one row, or with the chips under it. It takes the
/// whole width it is offered and draws its glass around the content, so the
/// choice depends on that width and not on how much of it was used last time.
struct ToolStripLayout: Layout {
    private static let vertical: CGFloat = 6
    private static let rowGap: CGFloat = 4

    private struct Measure {
        var plan: ToolStripArrangement.Plan
        var content: CGSize
        var rowHeight: CGFloat
        var title: CGSize
        var hint: CGSize
        var chips: CGSize
        /// What a six-digit stock would add to the glass's width.
        var spare: CGFloat

        /// The glass: the content and the strip's padding.
        var size: CGSize {
            CGSize(
                width: content.width + ToolStripArrangement.leading + ToolStripArrangement.trailing,
                height: content.height + 2 * ToolStripLayout.vertical
            )
        }
    }

    private func part(_ part: ToolStripPart, of subviews: Subviews) -> LayoutSubview? {
        subviews.first { $0[ToolStripPart.self] == part }
    }

    private func measure(width: CGFloat?, _ subviews: Subviews) -> Measure {
        let title = part(.title, of: subviews)?.sizeThatFits(.unspecified) ?? .zero
        let hintIdeal = part(.hint, of: subviews)?.sizeThatFits(.unspecified).width ?? 0
        let chips = part(.chips, of: subviews)?.sizeThatFits(.unspecified)
        let reserved = part(.reservedChips, of: subviews)?.sizeThatFits(.unspecified).width ?? 0
        let padding = ToolStripArrangement.leading + ToolStripArrangement.trailing
        let available = width.map { $0 - padding } ?? .infinity
        let plan = ToolStripArrangement.plan(
            available: available, title: title.width.rounded(.up), hint: hintIdeal.rounded(.up),
            chips: chips.map { max($0.width, reserved) }
        )
        let hint = part(.hint, of: subviews)?.sizeThatFits(ProposedViewSize(width: plan.textWidth, height: nil)) ?? .zero
        let chipsSize = chips ?? .zero
        let spacing = ToolStripArrangement.spacing
        let top = ToolStripArrangement.artWidth + spacing + plan.textWidth + spacing + ToolStripArrangement.cancelWidth
        var rowHeight = max(ToolStripArrangement.cancelWidth, title.height + hint.height)
        var content = CGSize(width: top, height: rowHeight)
        var spare: CGFloat = 0
        if chips != nil {
            let reservedWidth = max(chipsSize.width, reserved)
            if plan.isStacked {
                content.width = max(top, chipsSize.width)
                spare = max(top, reservedWidth) - content.width
                content.height = rowHeight + 2 * Self.rowGap + ToolStripArrangement.separatorWidth + chipsSize.height
            } else {
                rowHeight = max(rowHeight, chipsSize.height)
                content.width = top + 2 * spacing + ToolStripArrangement.separatorWidth + chipsSize.width
                spare = reservedWidth - chipsSize.width
                content.height = rowHeight
            }
        }
        return Measure(
            plan: plan, content: content, rowHeight: rowHeight, title: title, hint: hint, chips: chipsSize, spare: spare
        )
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        let measure = measure(width: width, subviews)
        let size = measure.size
        return CGSize(width: max(width ?? size.width, size.width), height: size.height)
    }

    func explicitAlignment(
        of guide: HorizontalAlignment, in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews,
        cache _: inout ()
    ) -> CGFloat? {
        guard guide == .toolStripEdge else { return nil }
        let measure = measure(width: bounds.width, subviews)
        return bounds.midX - (measure.size.width + measure.spare) / 2
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        let measure = measure(width: bounds.width, subviews)
        let size = measure.size
        let origin = CGPoint(x: bounds.midX - size.width / 2, y: bounds.minY)
        part(.background, of: subviews)?.place(at: origin, proposal: ProposedViewSize(size))

        let spacing = ToolStripArrangement.spacing
        let middle = origin.y + Self.vertical + measure.rowHeight / 2
        var x = origin.x + ToolStripArrangement.leading

        func place(_ name: ToolStripPart, width: CGFloat, height: CGFloat? = nil, y: CGFloat = middle) {
            part(name, of: subviews)?.place(
                at: CGPoint(x: x, y: y), anchor: .leading, proposal: ProposedViewSize(width: width, height: height)
            )
        }

        place(.art, width: ToolStripArrangement.artWidth)
        x += ToolStripArrangement.artWidth + spacing
        let textTop = middle - (measure.title.height + measure.hint.height) / 2
        place(.title, width: measure.plan.textWidth, y: textTop + measure.title.height / 2)
        place(.hint, width: measure.plan.textWidth, y: textTop + measure.title.height + measure.hint.height / 2)
        x += measure.plan.textWidth + spacing
        if measure.plan.isStacked {
            // The cross keeps to the strip's trailing edge, however wide the chips below are.
            x = origin.x + size.width - ToolStripArrangement.trailing - ToolStripArrangement.cancelWidth
            place(.cancel, width: ToolStripArrangement.cancelWidth)

            x = origin.x + ToolStripArrangement.leading
            let line = origin.y + Self.vertical + measure.rowHeight + Self.rowGap
            let lineWidth = size.width - ToolStripArrangement.leading - ToolStripArrangement.trailing
            place(.separator, width: lineWidth, height: ToolStripArrangement.separatorWidth, y: line)
            place(.chips, width: measure.chips.width, y: line + Self.rowGap + measure.chips.height / 2)
        } else {
            if part(.chips, of: subviews) != nil {
                place(.separator, width: ToolStripArrangement.separatorWidth, height: 28)
                x += ToolStripArrangement.separatorWidth + spacing
                place(.chips, width: measure.chips.width)
                x += measure.chips.width + spacing
            }
            place(.cancel, width: ToolStripArrangement.cancelWidth)
        }
        // Measured only: kept out of sight under the glass.
        place(.reservedChips, width: 0, height: 0)
    }
}
