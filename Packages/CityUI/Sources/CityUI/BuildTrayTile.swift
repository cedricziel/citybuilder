import CityCore
import CoreGraphics

/// What one tile of the iPhone's build tray shows. Spec: `platform-shells` /
/// Build tray marks what is missing, Locked tiles in the build tray.
struct BuildTrayTile: Equatable {
    let item: BuildItem
    /// Set on a category's first tile, all but the tray's first: its separator hangs on it.
    var startsCategory = false
    /// The price, or beside the lock what keeps the tile locked.
    let caption: String
    let spokenLabel: String
    let isLocked: Bool
    let isUnaffordable: Bool
    let isMissingGoods: Bool
    /// The caption names the island a garden grows on, in place of its price.
    var namesIsland = false
    /// The corner's good: the first one missing, else what the building makes.
    let badge: Good?

    var showsPrice: Bool {
        !isLocked && !namesIsland
    }

    /// The building; nil for a decoration.
    var kind: BuildingKind? {
        item.building
    }

    var category: BuildCategory? {
        BuildCategory.of(item)
    }
}

enum BuildTrayLayout {
    static let tileHeight: CGFloat = 80
    static let spacing: CGFloat = 8
    /// Paper around the tiles.
    static let padding: CGFloat = 6

    /// Narrow enough that at least 24 pt of a fifth tile shows in portrait, even after a jump to
    /// a category, whose separator pushes the row along: 87 is the screen's margins, the tray's
    /// padding, the separator, four gaps and that sliver. Never under 72, the narrowest phone's.
    static func tileWidth(screenWidth: CGFloat) -> CGFloat {
        min(84, max(72, ((screenWidth - 87) / 4).rounded(.down)))
    }

    /// The room an open tray takes beside the rail; over the dock it takes none.
    static func columnInset(layout: HUDLayout, isOpen: Bool, screenWidth: CGFloat) -> CGFloat {
        guard isOpen, layout.isPhone, layout.placement == .leftRail else { return 0 }
        return tileWidth(screenWidth: screenWidth) + 2 * padding + 8
    }

    /// An open tray or drawer covers the tool strip; on iPhone the strip stays
    /// for the first-hour guide's warning.
    static func showsToolStrip(drawerOpen: Bool, isPhone: Bool, showsGuide: Bool) -> Bool {
        !drawerOpen || (isPhone && showsGuide)
    }
}

extension GameSession {
    /// Every visible kind, category after category.
    var buildTrayTiles: [BuildTrayTile] {
        let anchor = viewedTile
        let tileToIsland = world.tileToIslandMap()
        // Summed once an island, as the HUD rebuilds the tiles each tick. From a
        // centre over water, footprints of different sizes reach different islands.
        var stocks: [IslandID?: [Good: Int]] = [:]
        var tiles: [BuildTrayTile] = []
        for category in BuildCategory.allCases {
            for (index, item) in BuildCategory.items(in: category, isHidden: isHidden).enumerated() {
                var tile: BuildTrayTile
                switch item {
                case let .building(kind):
                    let island = world.islandID(for: kind, at: anchor, tileToIsland: tileToIsland)
                    let stock = stocks[island] ?? world.islandStockpile(on: island, tileToIsland: tileToIsland)
                    stocks[island] = stock
                    tile = buildTrayTile(kind, anchor: anchor, stock: stock)
                case let .decoration(kind):
                    tile = decorationTile(kind)
                }
                tile.startsCategory = index == 0 && !tiles.isEmpty
                tiles.append(tile)
            }
        }
        return tiles
    }

    /// Money only: no locks, materials or island.
    private func decorationTile(_ kind: DecorationKind) -> BuildTrayTile {
        let caption = HUDViewModel.formatMoney(kind.price)
        return BuildTrayTile(
            item: .decoration(kind), caption: caption, spokenLabel: "\(kind.displayName), \(caption)",
            isLocked: false, isUnaffordable: world.economy.balance < kind.price, isMissingGoods: false, badge: nil
        )
    }

    private func buildTrayTile(_ kind: BuildingKind, anchor: TileCoordinate, stock: [Good: Int]) -> BuildTrayTile {
        let name = BuildTool.place(kind).displayName
        let caption = drawerCaption(for: kind)
        if isLocked(kind) {
            // A chapter's closed building has no tech to name: the caption says it is closed.
            return BuildTrayTile(
                item: .building(kind), caption: lockingTech(for: kind)?.displayName ?? caption, spokenLabel: "\(name), \(caption)",
                isLocked: true, isUnaffordable: false, isMissingGoods: false, badge: nil
            )
        }
        if let island = islandElsewhere(for: kind) {
            // It will be built over there: this island's money and goods say nothing about it.
            return BuildTrayTile(
                item: .building(kind), caption: caption, spokenLabel: "\(name), \(GameText.string("placement.onIsland.spoken", island))",
                isLocked: false, isUnaffordable: false, isMissingGoods: false, namesIsland: true,
                badge: BuildDrawerView.badge(for: kind)
            )
        }
        let spec = BuildingCatalog.spec(for: kind)
        // The breakdown says for VoiceOver whether a missing good is on its way.
        let isShort = world.materialCost(of: kind, for: .player).contains { stock[$0.key, default: 0] < $0.value }
        let breakdown = isShort ? costBreakdown(for: kind, anchor: anchor) ?? [:] : [:]
        let missing = Good.allCases.compactMap { good in
            breakdown[good].flatMap { $0.isShort ? (good: good, cost: $0) : nil }
        }
        let spoken = [name, caption] + missing.map { ToolStripView.label(for: $0.good, cost: $0.cost) }
        return BuildTrayTile(
            item: .building(kind), caption: caption, spokenLabel: spoken.joined(separator: ", "),
            isLocked: false, isUnaffordable: world.economy.balance < spec.cost,
            isMissingGoods: !missing.isEmpty, badge: missing.first?.good ?? BuildDrawerView.badge(for: kind)
        )
    }
}
