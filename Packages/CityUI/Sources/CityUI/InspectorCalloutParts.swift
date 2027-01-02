import CityCore
import SwiftUI

/// The callout's header: the building's picture, its name in serif and a
/// house's tier as a tag. Spec: `platform-shells` / Callout shows goods as icons.
struct CalloutTitle: View {
    let kind: BuildingKind?
    let title: String
    let tier: String?
    /// "Kelpwall, your island" for a port away from home.
    var place: String?

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            if let kind {
                BuildingIconLoader.image(for: kind)
                    .resizable()
                    .interpolation(BuildingIconLoader.interpolation(for: kind))
                    .scaledToFit()
                    .frame(width: 52, height: 42, alignment: .bottom)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(Parchment.title()).fixedSize(horizontal: false, vertical: true)
                if let place {
                    Text(place).font(.caption.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
                }
                if let tier {
                    Text(tier.uppercased())
                        .font(.caption2.weight(.bold))
                        .tracking(0.6)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .foregroundStyle(Parchment.paper)
                        .background(Parchment.ink, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                        .accessibilityLabel(tier)
                }
            }
            Spacer(minLength: 0)
        }
    }
}

/// A good's icon at a size.
struct GoodIcon: View {
    let good: Good
    var size: CGFloat = 18

    var body: some View {
        GoodIconLoader.image(for: good)
            .resizable()
            .interpolation(GoodIconLoader.interpolation)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// A house's needs, one chip each, the ones it lacks highlighted.
struct NeedChipsView: View {
    let chips: [NeedChip]

    var body: some View {
        FlowLayout(spacing: 5) {
            ForEach(chips, id: \.good) { chip in
                HStack(spacing: 4) {
                    GoodIcon(good: chip.good)
                    Text(chip.name)
                    if !chip.isMet {
                        Text(verbatim: "· \(GameText.string("inspector.need.shortTag"))")
                    }
                }
                .font(.caption.weight(chip.isMet ? .regular : .semibold))
                .foregroundStyle(chip.isMet ? Parchment.ink : Parchment.onShort)
                .padding(.leading, 4)
                .padding(.trailing, 8)
                .padding(.vertical, 2)
                .background(chip.isMet ? Parchment.sunk : Parchment.short, in: Capsule())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(chip.spokenLabel)
            }
        }
    }
}

/// How full a house is, or how far a building site.
struct CalloutMeter: View {
    let fill: Double
    let label: String

    var body: some View {
        Capsule()
            .fill(Parchment.ink.opacity(0.18))
            .frame(height: 6)
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    Capsule().fill(Parchment.meter).frame(width: proxy.size.width * fill)
                }
            }
            .accessibilityElement()
            .accessibilityLabel(label)
    }
}

/// What a producer takes in, an arrow, and what it makes, per cycle. A recipe too long for one row
/// wraps before the arrow rather than shrinking.
struct RecipeRow: View {
    let recipe: RecipeSummary

    var body: some View {
        FlowLayout(spacing: 5) {
            chips(recipe.inputs)
            // The arrow goes with what it points at.
            HStack(spacing: 5) {
                if !recipe.inputs.isEmpty {
                    Image(systemName: "arrow.right").font(.caption.weight(.semibold)).foregroundStyle(Parchment.edge)
                }
                chips(recipe.outputs)
                if recipe.ships > 0 {
                    Text(verbatim: GameText.string("count.ship", recipe.ships))
                        .font(.caption)
                        .padding(.leading, 7)
                        .modifier(RecipeChip())
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(recipe.spokenLabel)
    }

    private func chips(_ goods: [GoodAmount]) -> some View {
        ForEach(goods, id: \.good) { item in
            HStack(spacing: 3) {
                GoodIcon(good: item.good)
                Text(verbatim: "\(item.amount)").font(.caption.monospacedDigit())
            }
            .padding(.leading, 4)
            .modifier(RecipeChip())
        }
    }
}

/// Why the house has no luxury: for citizens that only this is missing, in bold, then the reason.
struct ShortageText: View {
    let note: ShortageNote

    var body: some View {
        text
            .font(.footnote)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var text: Text {
        guard let lead = note.lead else { return Text(verbatim: note.reason) }
        var paragraph = AttributedString(lead)
        paragraph.inlinePresentationIntent = .stronglyEmphasized
        paragraph += AttributedString(" " + note.reason)
        return Text(paragraph)
    }
}

/// Opens the road gap view from under a road notice.
struct RoadGapButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(GameText.string("roadGap.show"), systemImage: "eye")
                .font(.callout.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.bordered)
    }
}

/// The pill around one thing of a recipe.
private struct RecipeChip: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.trailing, 7)
            .padding(.vertical, 2)
            .background(Parchment.sunk, in: Capsule())
    }
}

/// What stops the building, on a dark red band.
struct ProblemAlert: View {
    let text: String

    var body: some View {
        Label(text, systemImage: "exclamationmark.triangle.fill")
            .font(.caption.weight(.semibold))
            .foregroundStyle(Parchment.onAlert)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Parchment.alert, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
    }
}

/// One line of the callout. It wraps at word gaps as far as it needs, so a
/// merchant house's stock of six goods never truncates at the callout width.
/// Spec: `platform-shells` / Market lines in the inspector.
struct InspectorKeyLine: View {
    let line: String

    var body: some View {
        Text(line).font(.caption).fixedSize(horizontal: false, vertical: true)
    }
}

/// Lays chips out in rows, wrapping to the next row when one is full. A chip
/// wider than a row gets the row's width, to wrap its text in.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
        let rows = rows(for: subviews, width: proposal.width ?? .infinity)
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(0, rows.count - 1))
        let width = rows.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        var y = bounds.minY
        for row in rows(for: subviews, width: bounds.width) {
            var x = bounds.minX
            for index in row.indices {
                let size = size(of: subviews[index], in: bounds.width)
                let centred = y + (row.height - size.height) / 2
                subviews[index].place(at: CGPoint(x: x, y: centred), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private func size(of chip: LayoutSubview, in width: CGFloat) -> CGSize {
        let ideal = chip.sizeThatFits(.unspecified)
        return ideal.width <= width ? ideal : chip.sizeThatFits(ProposedViewSize(width: width, height: nil))
    }

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func rows(for subviews: Subviews, width: CGFloat) -> [Row] {
        var rows: [Row] = [Row()]
        for index in subviews.indices {
            let size = size(of: subviews[index], in: width)
            let needed = rows[rows.count - 1].indices.isEmpty ? size.width : rows[rows.count - 1].width + spacing + size.width
            if needed > width, !rows[rows.count - 1].indices.isEmpty {
                rows.append(Row())
            }
            var row = rows[rows.count - 1]
            row.width = row.indices.isEmpty ? size.width : row.width + spacing + size.width
            row.height = max(row.height, size.height)
            row.indices.append(index)
            rows[rows.count - 1] = row
        }
        return rows
    }
}

/// Spec: `platform-shells` / Inspector callout.
public extension GameSession {
    /// Inspector model derived from the current snapshot + selection.
    var inspector: InspectorViewModel {
        guard let selectedTile else { return InspectorViewModel() }
        var model = InspectorViewModel.make(
            from: snapshot, tile: selectedTile, buildings: world.buildings, fireWatchCover: world.fireWatchCover(of:),
            shipyard: { ShipyardCard(for: $0, in: world) },
            shortage: { ShortageNote(for: $0, servedBy: snapshot.marketServing[$0.id]?.hub, in: world) },
            blamesWinter: { world.blamesWinter($0) },
            lovesStreet: { world.lovesItsStreet($0.id) }
        )
        if let id = world.occupiedTiles[selectedTile], let building = world.buildings[id] {
            model.siteWait = SiteWait(
                site: building, world: world, issues: snapshot.buildingIssues, isLocked: isLocked
            )
        }
        return model
    }

    /// The callout's Demolish: demolishes the selected building, asking
    /// first for a standing one, and clears the selection once it goes.
    func demolishSelection() {
        guard let tile = selectedTile else { return }
        requestDemolish(at: tile)
        if demolishRequest == nil {
            selectedTile = nil
        }
    }
}

/// The way out of a shortage, below what scrolls so that it is there on a short screen too.
struct ShortageButton: View {
    let session: GameSession
    let action: ShortageNote.Action
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button {
            session.follow(action, animated: !reduceMotion)
        } label: {
            Text(action.title).frame(maxWidth: .infinity)
        }
        .buttonStyle(PortButtonStyle(isPrimary: true))
        .disabled(session.isGameOver)
    }
}

/// A diamond on the edge of the card facing the building.
struct CalloutPointer: View {
    let placed: (origin: CGPoint, side: InspectorCalloutLayout.Side)
    let anchor: CGPoint
    let card: CGSize

    var body: some View {
        let (origin, side) = placed
        let alongY = min(max(anchor.y - origin.y - 6, 10), card.height - 22)
        let alongX = min(max(anchor.x - origin.x - 6, 10), card.width - 22)
        let offset = switch side {
        case .trailing: CGSize(width: -6, height: alongY)
        case .leading: CGSize(width: card.width - 6, height: alongY)
        case .below: CGSize(width: alongX, height: -6)
        case .above: CGSize(width: alongX, height: card.height - 6)
        }
        return Rectangle()
            .fill(Parchment.paper)
            .overlay(Rectangle().strokeBorder(Parchment.edge, lineWidth: Parchment.edgeWidth))
            .frame(width: 12, height: 12)
            .rotationEffect(.degrees(45))
            .offset(offset)
    }
}
