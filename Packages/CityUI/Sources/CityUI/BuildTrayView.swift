import CityCore
import SwiftUI

/// The iPhone's build tray: every building, a row over the dock or a column beside the rail. It
/// takes the place of the three category drawers and stays open. Spec: `platform-shells` /
/// Build tray on iPhone.
struct BuildTrayView: View {
    let session: GameSession
    @Binding var rail: BuildRailModel
    let layout: HUDLayout
    let screenWidth: CGFloat

    var body: some View {
        if rail.openDrawer != nil, !session.isGameOver {
            let isColumn = layout.placement == .leftRail
            let width = BuildTrayLayout.tileWidth(screenWidth: screenWidth)
            let padding = BuildTrayLayout.padding
            let anchor: UnitPoint = isColumn ? .top : .leading
            ScrollViewReader { proxy in
                ScrollView(isColumn ? .vertical : .horizontal, showsIndicators: false) {
                    stack(isColumn: isColumn) {
                        ForEach(session.buildTrayTiles, id: \.item) { tile in
                            cell(tile, isColumn: isColumn, width: width)
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollPosition(id: leadingTile, anchor: anchor)
                // A new tray (opened, or rebuilt on rotation) ignores the binding's first value.
                .onAppear {
                    if let item = rail.leadingTile { proxy.scrollTo(item, anchor: anchor) }
                }
            }
            .frame(
                width: isColumn ? width : nil,
                height: isColumn ? nil : BuildTrayLayout.tileHeight
            )
            // A row runs to the paper's far edge, so its last tile is visibly cut off.
            .padding([.leading, .vertical], padding)
            .padding(.trailing, isColumn ? padding : 0)
            .parchmentPanel(cornerRadius: HUDMetrics.cornerRadius)
            .hudChromeTypeSize()
            .panelTransition(PanelMotion.drawerStyle(for: layout.placement))
        }
    }

    private var leadingTile: Binding<BuildItem?> {
        Binding(
            get: { rail.leadingTile },
            // A tray leaving the screen reports no tile; its position stays.
            set: { if let item = $0 { rail.leadingTile = item } }
        )
    }

    private func stack(isColumn: Bool, @ViewBuilder content: () -> some View) -> some View {
        let spacing = BuildTrayLayout.spacing
        let layout = isColumn ? AnyLayout(VStackLayout(spacing: spacing)) : AnyLayout(HStackLayout(spacing: spacing))
        return layout { content() }
    }

    private func cell(_ tile: BuildTrayTile, isColumn: Bool, width: CGFloat) -> some View {
        // The separator scrolls with its category's first tile, so it is no stop of its own.
        stack(isColumn: isColumn) {
            if tile.startsCategory {
                Rectangle()
                    .fill(Parchment.edge.opacity(0.45))
                    .frame(width: isColumn ? 64 : 1, height: isColumn ? 1 : 64)
                    .accessibilityHidden(true)
            }
            button(tile, width: width)
        }
    }

    private func button(_ tile: BuildTrayTile, width: CGFloat) -> some View {
        let isArmed = session.selectedTool == tile.item.tool
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        // Not disabled when locked, which would dim the tech's name: `arm` ignores the tap.
        return Button {
            rail.arm(tile.item, in: session, keepsOpen: true)
        } label: {
            VStack(spacing: 3) {
                BuildingIconLoader.image(for: tile.item, in: session.world.culture)
                    .resizable()
                    .interpolation(BuildingIconLoader.interpolation(for: tile.item))
                    .scaledToFit()
                    .frame(maxWidth: 70)
                    .frame(height: 38, alignment: .bottom)
                    .grayscale(tile.isLocked ? 1 : 0)
                    .opacity(tile.isLocked ? 0.45 : 1)
                Text(tile.item.displayName)
                    .font(.system(size: 11, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                caption(tile)
            }
            .padding(.horizontal, 2)
            .padding(.vertical, 4)
            .frame(width: width, height: BuildTrayLayout.tileHeight, alignment: .top)
            .parchmentTile(isArmed: isArmed)
            .overlay(alignment: .topTrailing) { badge(tile) }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tile.spokenLabel)
        .accessibilityAddTraits(isArmed ? .isSelected : [])
    }

    private func caption(_ tile: BuildTrayTile) -> some View {
        let isPrice = tile.showsPrice
        let fill = tile.isUnaffordable ? Parchment.alert : Parchment.ink
        let ink = tile.isUnaffordable ? Parchment.onAlert : Parchment.paper
        return Text(tile.caption)
            .font(.system(size: 11, weight: .medium, design: isPrice ? .monospaced : .default))
            .foregroundStyle(isPrice ? ink : Parchment.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(.horizontal, isPrice ? 5 : 0)
            .background(isPrice ? fill : .clear, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
    }

    @ViewBuilder
    private func badge(_ tile: BuildTrayTile) -> some View {
        if tile.isLocked {
            Image(systemName: "lock.fill")
                .font(.system(size: 10))
                .frame(width: 14, height: 14)
                .modifier(TileBadgeDisc())
        } else if let good = tile.badge {
            GoodIcon(good: good, size: 14)
                .modifier(TileBadgeDisc(isMissing: tile.isMissingGoods))
        }
    }
}
