import CityCore
import SwiftUI

/// A port stop as the route planner lists it.
struct RouteStopRow: Equatable, Identifiable {
    /// Its number among the ports, from 1.
    let number: Int
    let port: EntityID
    let name: String
    /// What the ship does there, a line each; empty without goods.
    let goods: [String]

    var id: Int {
        number
    }
}

extension RouteAuthoringViewModel {
    /// A row for each port of the route; water stops have none. Spec:
    /// `platform-shells` / A row for each port of the route.
    ///
    /// Read from `ports`, not the snapshot, which changes on every tick.
    var stopRows: [RouteStopRow] {
        portStops.enumerated().map { index, port in
            let known = ports.first { $0.id == port }
            return RouteStopRow(
                number: index + 1, port: port, name: name(of: port, known),
                goods: ManifestEditorModel.shortLines(for: manifest[port] ?? [], atRival: known?.isYours == false)
            )
        }
    }

    private func name(of port: EntityID, _ known: RoutePort?) -> String {
        guard let known, !known.name.isEmpty else {
            return snapshot.map { RouteStopLabel.text(for: .port(id: port), in: $0) } ?? ""
        }
        return known.isYours
            ? GameText.string("routes.yourPortOn", known.name)
            : GameText.string("routes.rivalPort", known.name)
    }
}

/// The parts of the planner whose place a layout test reads.
enum RouteTarget: Hashable {
    case message
    case commit
    /// The "Goods" button of the port with this number.
    case goods(Int)
}

struct RouteTargets: PreferenceKey {
    static var defaultValue: [RouteTarget: Anchor<CGRect>] {
        [:]
    }

    static func reduce(value: inout [RouteTarget: Anchor<CGRect>], nextValue: () -> [RouteTarget: Anchor<CGRect>]) {
        value.merge(nextValue()) { first, _ in first }
    }
}

extension View {
    func routeTarget(_ target: RouteTarget) -> some View {
        anchorPreference(key: RouteTargets.self, value: .bounds) { [target: $0] }
    }
}

/// Its one subview, a scroll view of rows, at the height of its content up to
/// `most` rows and part of the next, and shorter where there is less room.
/// Asked for its own height it claims no more than one row, so that
/// `ViewThatFits` keeps it while that much fits.
struct RowsHeightLayout: Layout {
    let row: CGFloat
    let most: CGFloat
    /// The part of the next row that shows there is more.
    private static let peek: CGFloat = 0.35

    /// The height for `content` in `available`: a list that scrolls never ends between two rows.
    func height(of content: CGFloat, in available: CGFloat) -> CGFloat {
        let limit = min(available, row * (most + Self.peek))
        guard content > limit else { return content }
        // The slack keeps a rounding error from costing a whole row.
        let whole = (limit / row - Self.peek + 0.001).rounded(.down)
        return whole < 1 ? limit : row * (whole + Self.peek)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
        guard let list = subviews.first else { return .zero }
        let ideal = list.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        let height = proposal.height.map { height(of: ideal.height, in: $0) } ?? min(ideal.height, row)
        return CGSize(width: proposal.width ?? ideal.width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}

/// The port rows, each with the button that opens its goods.
struct RouteStopList: View {
    let rows: [RouteStopRow]
    let edit: (RouteStopRow) -> Void

    var body: some View {
        VStack(spacing: 0) {
            ForEach(rows) { row in
                // One view for each id: a scroll to a row's number must not stop at its divider.
                VStack(spacing: 0) {
                    Divider()
                    RouteStopRowView(row: row) { edit(row) }
                }
                .id(row.id)
            }
        }
    }
}

private struct RouteStopRowView: View {
    let row: RouteStopRow
    let edit: () -> Void
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .footnote) private var disc: CGFloat = 24

    var body: some View {
        // The button goes under the words once they need the whole width.
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(spacing: 8))
        layout {
            HStack(spacing: 8) {
                Text(verbatim: "\(row.number)")
                    .font(.footnote.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.background)
                    .frame(minWidth: disc, minHeight: disc)
                    .background(.primary, in: Circle())
                words
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            goodsButton
        }
        .padding(.vertical, 4)
        .frame(minHeight: 52)
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: row.name).font(.subheadline.weight(.semibold))
            if row.goods.isEmpty {
                Text(l10n: "routes.noGoodsYet")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.amberText(colorScheme))
            }
            ForEach(Array(row.goods.enumerated()), id: \.offset) { _, line in
                Text(verbatim: line).font(.footnote.weight(.medium))
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var goodsButton: some View {
        Group {
            // A port without goods asks for them.
            if row.goods.isEmpty {
                button.buttonStyle(.borderedProminent)
            } else {
                button.buttonStyle(.bordered)
            }
        }
        .accessibilityLabel(GameText.string("routes.goodsAt", row.name))
        .accessibilityHint(GameText.string("routes.editStopHint"))
        .routeTarget(.goods(row.number))
    }

    private var button: some View {
        Button(action: edit) {
            Text(l10n: "routes.goods").tallLabel()
        }
    }
}
