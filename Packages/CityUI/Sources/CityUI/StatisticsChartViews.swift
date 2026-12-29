import Charts
import CityCore
import SwiftUI

private enum StatisticsPalette {
    static let made = Color.blue
    static let used = Color.orange
    static let stuck = Color.red
    static let stored = Color.gray
    static let flowColours: [Color] = [made, used]
    /// In `StatisticsModel.moneySeries` order.
    static let moneyColours: [Color] = [.green, .blue, .orange, .purple]
}

/// The names a chart's values go by, which VoiceOver reads.
private enum ChartAxis {
    static var season: String {
        GameText.string("stats.axis.season")
    }

    static var units: String {
        GameText.string("stats.axis.units")
    }

    static var money: String {
        GameText.string("stats.axis.money")
    }

    static var kind: String {
        GameText.string("stats.axis.kind")
    }

    static var residents: String {
        GameText.string("stats.axis.residents")
    }

    static var tier: String {
        GameText.string("stats.axis.tier")
    }

    static var town: String {
        GameText.string("stats.axis.town")
    }

    static var storeCap: String {
        GameText.string("stats.axis.storeCap")
    }

    static var share: String {
        GameText.string("stats.axis.share")
    }

    static var balance: String {
        GameText.string("stats.axis.balance")
    }
}

/// Season numbers as x axis marks, labelled from the calendar.
@AxisContentBuilder
private func seasonAxis(_ model: StatisticsModel, _ seasons: [Int]) -> some AxisContent {
    AxisMarks(values: seasons) { value in
        AxisValueLabel(centered: true) {
            if let season = value.as(Int.self) { Text(model.axisLabel(ofSeason: season)).font(.caption2) }
        }
    }
}

/// One bar per season, dodged beside the other flow's.
@ChartContentBuilder
private func flowBars(_ points: [StatisticsModel.Point], name: String) -> some ChartContent {
    ForEach(points) { (point: StatisticsModel.Point) in
        BarMark(x: .value(ChartAxis.season, point.season), y: .value(ChartAxis.units, point.value), width: .fixed(7))
            .position(by: .value(ChartAxis.kind, name))
            .foregroundStyle(by: .value(ChartAxis.kind, name))
    }
}

/// One bar per season and series, stacked, coloured by the series' name.
@ChartContentBuilder
private func moneyBars(_ allSeries: [StatisticsModel.Series]) -> some ChartContent {
    ForEach(allSeries) { (series: StatisticsModel.Series) in
        ForEach(series.points) { (point: StatisticsModel.Point) in
            BarMark(x: .value(ChartAxis.season, point.season), y: .value(ChartAxis.money, point.value), width: .fixed(14))
                .foregroundStyle(by: .value(ChartAxis.kind, series.name))
        }
    }
}

@ChartContentBuilder
private func tierAreas(_ allSeries: [StatisticsModel.Series]) -> some ChartContent {
    ForEach(allSeries) { (series: StatisticsModel.Series) in
        ForEach(series.points) { (point: StatisticsModel.Point) in
            AreaMark(x: .value(ChartAxis.season, point.season), y: .value(ChartAxis.residents, point.value))
                .foregroundStyle(by: .value(ChartAxis.tier, series.name))
        }
    }
}

@ChartContentBuilder
private func townLines(_ allSeries: [StatisticsModel.Series]) -> some ChartContent {
    ForEach(allSeries) { (series: StatisticsModel.Series) in
        ForEach(series.points) { (point: StatisticsModel.Point) in
            LineMark(x: .value(ChartAxis.season, point.season), y: .value(ChartAxis.residents, point.value))
                .foregroundStyle(by: .value(ChartAxis.town, series.name))
        }
    }
}

@ChartContentBuilder
private func storeMarks(_ points: [StatisticsModel.Point]) -> some ChartContent {
    ForEach(points) { (point: StatisticsModel.Point) in
        AreaMark(x: .value(ChartAxis.season, point.season), y: .value(ChartAxis.units, point.value))
            .foregroundStyle(StatisticsPalette.stored.opacity(0.2))
        LineMark(x: .value(ChartAxis.season, point.season), y: .value(ChartAxis.units, point.value))
            .foregroundStyle(StatisticsPalette.stored)
    }
}

/// A dashed line at the store cap, labelled, when there is one.
@ChartContentBuilder
private func capRule(_ cap: Int) -> some ChartContent {
    ForEach([cap].filter { $0 > 0 }, id: \.self) { (value: Int) in
        RuleMark(y: .value(ChartAxis.storeCap, value))
            .foregroundStyle(StatisticsPalette.stuck)
            .lineStyle(StrokeStyle(lineWidth: 1, dash: [5, 4]))
            .annotation(position: .top, alignment: .trailing) {
                Text(l10n: "stats.storeCap", value).font(.caption2).foregroundStyle(StatisticsPalette.stuck)
            }
    }
}

private struct StuckPoint: Identifiable {
    let season: Int
    let share: Double

    var id: Int {
        season
    }
}

@ChartContentBuilder
private func stuckBars(_ points: [StuckPoint]) -> some ChartContent {
    ForEach(points) { (point: StuckPoint) in
        BarMark(x: .value(ChartAxis.season, point.season), y: .value(ChartAxis.share, point.share), width: .fixed(14))
            .foregroundStyle(StatisticsPalette.stuck)
    }
}

struct StatisticsGoodDetailView: View {
    let model: StatisticsModel
    let good: Good

    var body: some View {
        let detail = model.detail(of: good)
        let seasons = detail.row.made.map(\.season)
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                GoodIconLoader.image(for: good).resizable().frame(width: 32, height: 32)
                Text(detail.row.name).font(.title2.weight(.bold))
                Spacer()
            }
            // German's five don't fit one row of a small phone.
            FlowLayout(spacing: 20) {
                ForEach(detail.figures, id: \.title) { entry in
                    figure(entry.title, entry.value)
                }
            }
            Text(l10n: "stats.madeUsed").font(.footnote.weight(.semibold))
            Chart {
                flowBars(detail.row.made, name: StatisticsModel.flowNames[0])
                flowBars(detail.row.used, name: StatisticsModel.flowNames[1])
            }
            .chartForegroundStyleScale(domain: StatisticsModel.flowNames, range: StatisticsPalette.flowColours)
            .chartXAxis { seasonAxis(model, seasons) }
            .chartXScale(range: .plotDimension(padding: 10))
            .frame(height: 150)
            .accessibilityLabel(GameText.string("stats.a11y.madeUsed", detail.row.name))
            Text(l10n: "stats.inStore").font(.footnote.weight(.semibold))
            Chart {
                storeMarks(detail.stored)
                capRule(detail.storeCap)
            }
            .chartYScale(domain: 0 ... max(detail.storeCap, detail.stored.map(\.value).max() ?? 0, 1))
            .chartXAxis { seasonAxis(model, seasons) }
            .chartXScale(range: .plotDimension(padding: 10))
            .frame(height: 100)
            .accessibilityLabel(GameText.string("stats.a11y.inStore", detail.row.name))
            stuckStrip(detail, seasons: seasons)
            producers(detail)
        }
    }

    private func figure(_ title: String, _ value: Int) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title.uppercased(with: Language.current.locale)).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            Text(verbatim: "\(value)").font(.title3.weight(.semibold)).monospacedDigit()
        }
        .fixedSize()
    }

    @ViewBuilder
    private func stuckStrip(_ detail: StatisticsModel.GoodDetail, seasons: [Int]) -> some View {
        if detail.stuckShare.contains(where: { $0 > 0 }) {
            Text(l10n: "stats.stopped").font(.footnote.weight(.semibold)).foregroundStyle(StatisticsPalette.stuck)
            Chart { stuckBars(Array(zip(seasons, detail.stuckShare)).map(StuckPoint.init)) }
                .chartYScale(domain: 0 ... 1)
                .chartYAxis(.hidden)
                .chartXAxis { seasonAxis(model, seasons) }
                .chartXScale(range: .plotDimension(padding: 10))
                .frame(height: 50)
                .accessibilityLabel(GameText.string("stats.a11y.stopped", detail.row.name))
        }
    }

    @ViewBuilder
    private func producers(_ detail: StatisticsModel.GoodDetail) -> some View {
        if !detail.producers.isEmpty {
            Text(l10n: "stats.producers").font(.footnote.weight(.semibold))
            ForEach(detail.producers) { share in
                VStack(alignment: .leading, spacing: 4) {
                    Text(share.name)
                    GeometryReader { proxy in
                        HStack(spacing: 0) {
                            Rectangle().fill(.green).frame(width: proxy.size.width * share.working)
                            Rectangle().fill(.orange).frame(width: proxy.size.width * share.waiting)
                            Rectangle().fill(.red).frame(width: proxy.size.width * share.stuck)
                            Rectangle().fill(.gray).frame(width: proxy.size.width * share.blocked)
                        }
                        .clipShape(Capsule())
                    }
                    .frame(height: 12)
                    Text(share.caption)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

struct StatisticsMoneyTab: View {
    let model: StatisticsModel

    var body: some View {
        let seasons: [Int] = model.balance.map(\.season)
        let allSeries: [StatisticsModel.Series] = model.moneySeries
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(l10n: "stats.income").font(.footnote.weight(.semibold))
                Chart { moneyBars(allSeries) }
                    .chartForegroundStyleScale(domain: allSeries.map(\.name), range: StatisticsPalette.moneyColours)
                    .chartXAxis { seasonAxis(model, seasons) }
                    .chartXScale(range: .plotDimension(padding: 10))
                    .frame(height: 200)
                    .accessibilityLabel(GameText.string("stats.a11y.income"))
                Text(l10n: "stats.balance").font(.footnote.weight(.semibold))
                Chart(model.balance) { point in
                    LineMark(x: .value(ChartAxis.season, point.season), y: .value(ChartAxis.balance, point.value))
                }
                .chartYScale(domain: .automatic(includesZero: false))
                .chartXAxis { seasonAxis(model, seasons) }
                .chartXScale(range: .plotDimension(padding: 10))
                .frame(height: 120)
                .accessibilityLabel(GameText.string("stats.a11y.balance"))
            }
            .padding()
        }
    }
}

struct StatisticsPeopleTab: View {
    let model: StatisticsModel

    var body: some View {
        let seasons = model.balance.map(\.season)
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(l10n: "stats.byTier").font(.footnote.weight(.semibold))
                Chart { tierAreas(model.tiers) }
                    .chartXAxis { seasonAxis(model, seasons) }
                    .chartXScale(range: .plotDimension(padding: 10))
                    .frame(height: 260)
                    .accessibilityLabel(GameText.string("stats.a11y.byTier"))
            }
            .padding()
        }
    }
}

struct StatisticsRivalsTab: View {
    let model: StatisticsModel

    var body: some View {
        let seasons = model.balance.map(\.season)
        let lines: [StatisticsModel.Series] = model.residentLines
        let lineColours: [Color] = model.residentLineColours.map { Color(hex: $0) }
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(l10n: "stats.byTown").font(.footnote.weight(.semibold))
                Chart { townLines(lines) }
                    .chartForegroundStyleScale(domain: lines.map(\.name), range: lineColours)
                    .chartXAxis { seasonAxis(model, seasons) }
                    .chartXScale(range: .plotDimension(padding: 10))
                    .frame(height: 220)
                    .accessibilityLabel(GameText.string("stats.a11y.byTown"))
                ForEach(model.standings) { row in
                    HStack(spacing: 10) {
                        Circle().fill(Color(hex: row.colourHex)).frame(width: 12, height: 12)
                        Text(row.name).fontWeight(row.isPlayer ? .bold : .regular)
                        Spacer()
                        Text(verbatim: "\(row.residents)").monospacedDigit()
                        Text(row.age).foregroundStyle(.secondary)
                        Text(row.wealth).monospacedDigit()
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .padding()
        }
    }
}
