import CityCore
import SwiftUI

/// The iPhone's stocks panel: the goods that matter in three columns, or every good, each
/// opening its own page. Spec: `platform-shells` / Stocks panel on iPhone.
struct StocksPanelView: View {
    /// The panel's width beside the rail; in portrait it takes the screen's.
    static let landscapeWidth: CGFloat = 372
    static let margin: CGFloat = 12

    let session: GameSession
    let layout: HUDLayout

    private var hud: HUDViewModel {
        session.hud
    }

    var body: some View {
        if session.phonePanel == .stocks, !hud.stocksPanelRow.isEmpty {
            let all = hud.stocksPanelRow
            let goods = hud.showsAllGoods ? all : hud.stocksShortList
            let page = session.stocksGoodPage
            ZStack(alignment: .top) {
                // The list stays under a page, so Back finds it as it was.
                VStack(spacing: 0) {
                    header(goodsCount: all.count)
                    // All goods scroll where the screen is too short for them.
                    ViewThatFits(in: .vertical) {
                        grid(goods)
                        ScrollView { grid(goods) }
                    }
                }
                .opacity(page == nil ? 1 : 0)
                .allowsHitTesting(page == nil)
                .accessibilityHidden(page != nil)
                if let page {
                    VStack(spacing: 4) {
                        pageHeader(page)
                        ViewThatFits(in: .vertical) {
                            StocksGoodPageBody(page: page)
                            ScrollView { StocksGoodPageBody(page: page) }
                        }
                    }
                }
            }
            .padding(.horizontal, Self.margin)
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
            closeButton
        }
    }

    private var closeButton: some View {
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

    private func pageHeader(_ page: StocksGoodPage) -> some View {
        let chip = hud.chip(for: page.good)
        return HStack(spacing: 8) {
            Button {
                hud.closeStocksPage()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "chevron.left")
                        .font(.footnote.weight(.bold))
                    GoodIcon(good: chip.good, size: 24)
                    Text(verbatim: "\(chip.good.displayName) \(chip.count)")
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(GameText.string("stocks.good.back"))
            .accessibilityValue(spoken(chip))
            if chip.isShort {
                shortTag.accessibilityHidden(true)
            }
            Spacer(minLength: 0)
            closeButton
        }
    }

    private func grid(_ goods: [HUDGoodChip]) -> some View {
        let column = GridItem(.flexible(), spacing: 8, alignment: .leading)
        return LazyVGrid(columns: [column, column, column], alignment: .leading, spacing: 6) {
            ForEach(goods, id: \.good, content: cell)
        }
    }

    private var shortTag: some View {
        Text(verbatim: GameText.string("inspector.need.shortTag"))
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 5)
            .foregroundStyle(Parchment.onShort)
            .background(Parchment.short, in: RoundedRectangle(cornerRadius: 4))
    }

    private func spoken(_ chip: HUDGoodChip) -> String {
        let counted = "\(chip.good.displayName) \(chip.count)"
        return chip.isShort ? GameText.string("inspector.need.short", counted) : counted
    }

    private func cell(_ chip: HUDGoodChip) -> some View {
        Button {
            hud.openStocksPage(chip.good)
        } label: {
            cellContent(chip)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(spoken(chip))
    }

    private func cellContent(_ chip: HUDGoodChip) -> some View {
        HStack(spacing: 7) {
            GoodIcon(good: chip.good, size: 24)
            VStack(alignment: .leading, spacing: 0) {
                Text(chip.good.displayName)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                HStack(spacing: 5) {
                    Text(verbatim: "\(chip.count)")
                        .font(.system(.footnote, design: .monospaced).weight(.semibold))
                        .foregroundStyle(chip.isShort ? Color.red : Color.primary)
                    if chip.isShort {
                        shortTag
                    }
                }
                .lineLimit(1)
            }
        }
    }
}
