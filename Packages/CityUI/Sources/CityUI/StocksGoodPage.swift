import CityCore
import SwiftUI

/// What the iPhone's stocks panel says about one good: what came in and who used it, this season
/// and last, and the building sites that wait for it. Spec: `platform-shells` / The page says who
/// used the good.
struct StocksGoodPage: Equatable {
    struct Row: Equatable {
        let label: String
        /// This season's units, then last season's once one has ended.
        let figures: [Int]
    }

    struct Waiting: Equatable {
        let text: String
        /// The kind of the oldest waiting site, for its picture.
        let kind: BuildingKind
    }

    struct Section: Equatable {
        /// Nil for the sales, which nobody used.
        let title: String?
        let rows: [Row]
    }

    let good: Good
    let columns: [String]
    /// Empty where nothing came in or went out in either season.
    let sections: [Section]
    let waiting: Waiting?
    /// The figures are the town's, and the player has more than one island.
    let countsAllIslands: Bool

    init(good: Good, snapshot: WorldSnapshot, island: IslandID?) {
        self.good = good
        let last = snapshot.statistics.seasons.last
        let seasons = [snapshot.statistics.current, last].compactMap(\.self).map { $0.goods[good] ?? GoodFlow() }
        columns = [GameText.string("stocks.good.thisSeason")] + (last == nil ? [] : [GameText.string("stocks.good.lastSeason")])

        func rows(_ flows: [(String, KeyPath<GoodFlow, Int>)]) -> [Row] {
            flows.compactMap { key, path in
                let figures = seasons.map { $0[keyPath: path] }
                return figures.allSatisfy { $0 == 0 } ? nil : Row(label: GameText.string(key), figures: figures)
            }
        }
        sections = [
            Section(
                title: GameText.string("stocks.good.cameIn"),
                rows: rows([("stats.figure.made", \.made), ("stats.figure.bought", \.bought)])
            ),
            Section(title: GameText.string("stocks.good.usedBy"), rows: rows([
                ("stocks.good.houses", \.usedByHouses),
                ("stocks.good.workshops", \.usedByProduction),
                ("stocks.good.sites", \.usedByConstruction)
            ])),
            Section(title: nil, rows: rows([("stats.figure.sold", \.sold)]))
        ].filter { !$0.rows.isEmpty }

        let sites = Self.waitingSites(for: good, snapshot: snapshot, island: island)
        waiting = sites.first.map { oldest in
            Waiting(text: Self.waitingLine(good, missing: sites.map(\.missing)), kind: oldest.kind)
        }
        let islands = snapshot.buildings.values.lazy.filter { $0.owner == .player }
            .compactMap { snapshot.island(at: $0.anchor) }
        let first = islands.first { _ in true }
        countsAllIslands = islands.contains { $0 != first }
    }

    /// The player's sites on `island` that still miss `good`, oldest first.
    private static func waitingSites(
        for good: Good, snapshot: WorldSnapshot, island: IslandID?
    ) -> [(kind: BuildingKind, missing: Int)] {
        guard let island else { return [] }
        let waiting = snapshot.buildings.values.filter {
            $0.owner == .player && $0.state == .constructing && $0.constructionState == .waitingForMaterials
                && snapshot.island(at: $0.anchor) == island
        }
        return waiting.sorted { $0.id.raw < $1.id.raw }.compactMap { building in
            let needed = BuildingCatalog.spec(for: building.kind).materialCost[good] ?? 0
            let missing = needed - (building.materialsDelivered[good] ?? 0)
            return missing > 0 ? (building.kind, missing) : nil
        }
    }

    private static func waitingLine(_ good: Good, missing: [Int]) -> String {
        let units = missing.reduce(0, +)
        let amount = "\(units) \(GameText.inSentence(good.name(counting: units)))"
        return missing.count == 1
            ? GameText.string("stocks.good.waiting.one", amount)
            : GameText.string("stocks.good.waiting.many", missing.count, amount)
    }
}

extension GameSession {
    /// The open good's page, nil while the panel lists the goods.
    var stocksGoodPage: StocksGoodPage? {
        guard let good = hud.stocksPageGood else { return nil }
        return StocksGoodPage(good: good, snapshot: snapshot, island: hud.currentIsland?.id)
    }
}

struct StocksPageMetrics {
    let column, row, figure, note: Font

    static let standard = StocksPageMetrics(
        column: .caption.weight(.semibold),
        row: .footnote,
        figure: .system(.footnote, design: .monospaced).weight(.semibold),
        note: .footnote.weight(.semibold)
    )
}

/// Everything under the page's header.
struct StocksGoodPageBody: View {
    let page: StocksGoodPage
    var metrics = StocksPageMetrics.standard

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if page.sections.isEmpty {
                Text(verbatim: GameText.string("stocks.good.none"))
                    .font(metrics.row)
                    .foregroundStyle(.secondary)
                    .wraps()
            } else {
                table
                if page.countsAllIslands {
                    Text(verbatim: GameText.string("stocks.good.allIslands"))
                        .font(metrics.column)
                        .foregroundStyle(.secondary)
                        .wraps()
                }
            }
            if let waiting = page.waiting {
                HStack(spacing: 8) {
                    BuildingIconLoader.image(for: waiting.kind)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 22, height: 22)
                        .accessibilityHidden(true)
                    Text(verbatim: waiting.text).wraps()
                }
                .font(metrics.note)
                .foregroundStyle(Parchment.onWaiting)
                .padding(.horizontal, 9)
                .padding(.vertical, 7)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Parchment.waiting, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var table: some View {
        Grid(alignment: .trailing, horizontalSpacing: 10, verticalSpacing: 6) {
            GridRow {
                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                ForEach(page.columns, id: \.self) { column in
                    Text(verbatim: column)
                        .font(metrics.column)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.trailing)
                        .wraps()
                }
            }
            .accessibilityHidden(true)
            ForEach(page.sections, id: \.title) { section in
                Divider()
                if let title = section.title {
                    Text(verbatim: title)
                        .font(metrics.column)
                        .foregroundStyle(.secondary)
                        .wraps()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityAddTraits(.isHeader)
                }
                ForEach(section.rows, id: \.label, content: row)
            }
        }
    }

    private func row(_ row: StocksGoodPage.Row) -> some View {
        let spoken = [row.label] + zip(page.columns, row.figures).map { "\($0) \($1)" }
        return GridRow {
            Text(verbatim: row.label)
                .font(metrics.row)
                .wraps()
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityLabel(spoken.joined(separator: ", "))
            ForEach(row.figures.indices, id: \.self) { index in
                Text(verbatim: "\(row.figures[index])")
                    .font(metrics.figure)
                    .accessibilityHidden(true)
            }
        }
    }
}

private extension View {
    /// A line too long for the panel breaks rather than losing its end.
    func wraps() -> some View {
        fixedSize(horizontal: false, vertical: true)
    }
}
