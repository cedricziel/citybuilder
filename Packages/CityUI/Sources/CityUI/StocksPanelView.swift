import CityCore
import SwiftUI

/// The iPhone's stocks panel: the goods that matter in three columns, or every good. Spec:
/// `platform-shells` / Stocks panel on iPhone.
struct StocksPanelView: View {
    /// The panel's width beside the rail; in portrait it takes the screen's.
    static let landscapeWidth: CGFloat = 372

    let session: GameSession
    let layout: HUDLayout

    private var hud: HUDViewModel {
        session.hud
    }

    var body: some View {
        if session.phonePanel == .stocks, !hud.stocksPanelRow.isEmpty {
            let all = hud.stocksPanelRow
            let goods = hud.showsAllGoods ? all : hud.stocksShortList
            VStack(spacing: 0) {
                header(goodsCount: all.count)
                // All goods scroll where the screen is too short for them.
                ViewThatFits(in: .vertical) {
                    grid(goods)
                    ScrollView { grid(goods) }
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 4)
            .padding(.bottom, 10)
            .frame(width: layout.placement == .leftRail ? Self.landscapeWidth : nil)
            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: HUDMetrics.cornerRadius, style: .continuous))
            .hudChromeTypeSize()
            .measuringHUDPanel()
            .accessibilityElement(children: .contain)
            .accessibilityLabel(GameText.string("a11y.islandStocksTitle"))
            .panelTransition(.slide(.bottom))
        }
    }

    private func header(goodsCount: Int) -> some View {
        HStack(spacing: 8) {
            Text(verbatim: GameText.string("stocks.title", hud.currentIslandName ?? GameText.string("hud.island")))
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            Button {
                hud.showsAllGoods.toggle()
            } label: {
                Text(
                    verbatim: hud.showsAllGoods
                        ? GameText.string("stocks.onlyWhatMatters")
                        : GameText.string("stocks.all", goodsCount)
                )
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.accentColor)
                .lineLimit(1)
                .frame(minHeight: 44)
                .padding(.horizontal, 8)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Button {
                session.toggleStocks()
            } label: {
                Image(systemName: "xmark")
                    .font(.footnote.weight(.bold))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(GameText.string("common.close"))
            .padding(.trailing, -8)
        }
    }

    private func grid(_ goods: [HUDGoodChip]) -> some View {
        let column = GridItem(.flexible(), spacing: 8, alignment: .leading)
        return LazyVGrid(columns: [column, column, column], alignment: .leading, spacing: 6) {
            ForEach(goods, id: \.good, content: cell)
        }
    }

    private func cell(_ chip: HUDGoodChip) -> some View {
        let name = chip.good.displayName
        let short = GameText.string("inspector.need.shortTag")
        return HStack(spacing: 7) {
            GoodIconLoader.image(for: chip.good)
                .resizable()
                .interpolation(GoodIconLoader.interpolation)
                .frame(width: 24, height: 24)
            VStack(alignment: .leading, spacing: 0) {
                Text(name)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                HStack(spacing: 5) {
                    Text(verbatim: "\(chip.count)")
                        .font(.system(.footnote, design: .monospaced).weight(.semibold))
                        .foregroundStyle(chip.isShort ? Color.red : Color.primary)
                    if chip.isShort {
                        Text(verbatim: short)
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 5)
                            .foregroundStyle(Parchment.onShort)
                            .background(Parchment.short, in: RoundedRectangle(cornerRadius: 4))
                    }
                }
                .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            chip.isShort ? GameText.string("inspector.need.short", "\(name) \(chip.count)") : "\(name) \(chip.count)"
        )
    }
}
