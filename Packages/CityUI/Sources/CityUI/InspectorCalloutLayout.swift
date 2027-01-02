import CityCore
import CoreGraphics
import SwiftUI

/// Places the inspector callout next to the selected building. Spec:
/// `platform-shells` / Inspector callout.
public enum InspectorCalloutLayout {
    public static let width: CGFloat = 220

    /// A TV is read from across the room: at 220 points the market rows
    /// wrap mid-word on a 1920-point screen.
    public static func width(for idiom: HUDIdiom) -> CGFloat {
        switch idiom {
        case .tv: 520
        // "Its road doesn't reach a warehouse or the town center" breaks "cen-ter" at 220 points; a
        // phone has the width to spare.
        case .phone: 264
        case .pad, .mac: width
        }
    }

    /// A port that brings goods home holds two buttons side by side.
    public static func portWidth(for idiom: HUDIdiom) -> CGFloat {
        switch idiom {
        case .tv: width(for: .tv)
        case .phone: 300
        case .pad, .mac: 350
        }
    }

    /// Gap from the building's edge: beside it in the rail layout, below it
    /// in the dock layout.
    public static let sideGap: CGFloat = 14
    public static let belowGap: CGFloat = 12
    /// Tiles around a selected road whose buildings the callout leaves visible: it would otherwise
    /// sit on the farm the road leads to.
    static let neighbourReach = 3
    /// The least height a callout keeps its footer and a line of text in.
    static let minHeight: CGFloat = 96
    /// Under this height the header scrolls with the details, so Demolish stays on screen.
    static let unscrolledHeight: CGFloat = 260
    /// The least of a scrolling list that stays, about one row.
    static let minListHeight: CGFloat = 44
    /// What a warning and the lines that go with it can add to a card.
    static let warningRoom: CGFloat = 90
    static let spacing: CGFloat = 6
    static let padding = CGSize(width: 12, height: 10)

    /// Room above a card that can warn and doesn't yet, so its warning has somewhere to go.
    static func roomAbove(_ viewModel: InspectorViewModel) -> CGFloat {
        let canWarn = !viewModel.needChips.isEmpty || viewModel.recipe != nil
        return canWarn && viewModel.problem == nil ? warningRoom : 0
    }

    /// What a card with a held footer keeps to.
    struct HeldRoom: Equatable {
        /// Where the card may go.
        let area: CGRect
        let maxHeight: CGFloat
        /// A card too tall for `area` keeps to its bottom and reaches out over its top.
        var keepsBottom = false
    }

    /// The footer of a card that settled.
    struct HeldFooter {
        let frame: CGRect
        /// It stands in two rows.
        let wraps: Bool
        /// The least a button's touch area is across.
        let touchMinimum: CGFloat
    }

    /// A message banner above the footer draws over the card, which stays where it is and only
    /// shortens its list; a list that `keepsList` for its buttons isn't even shortened. A banner
    /// along the bottom that reaches the footer moves it up by the overlap. Where the footer wraps,
    /// it moves by its whole height and half a touch area at least: by less, Demolish's touch area
    /// would reach where the row above was. A banner from above that reaches the footer is cleared
    /// like any panel. `open` is the free area without the banner.
    static func heldRoom(
        under held: HeldFooter, banner: SessionBannerFrame?, open: CGRect, clearOfBanner: CGRect, keepsList: Bool = false,
        settledTop: CGFloat? = nil
    ) -> HeldRoom {
        let footer = held.frame
        var area = open
        // A list that settled under a banner keeps that top when the banner leaves.
        var ceiling = max(open.minY, settledTop ?? open.minY)
        if let frame = banner?.frame, frame.minX < footer.maxX, frame.maxX > footer.minX, frame.minY < footer.maxY {
            if banner?.isAlongBottom == true {
                let clearOfOldSpot = held.wraps ? footer.minY - held.touchMinimum / 2 : .infinity
                let bottom = min(open.maxY, frame.minY - MinimapLayout.gap, clearOfOldSpot)
                area.size.height = max(0, bottom - area.minY)
                return HeldRoom(area: area, maxHeight: area.height, keepsBottom: true)
            }
            if frame.maxY <= footer.minY {
                if !keepsList { ceiling = max(ceiling, frame.maxY + MinimapLayout.gap) }
            } else {
                area = clearOfBanner
                ceiling = area.minY
            }
        }
        return HeldRoom(area: area, maxHeight: max(0, min(area.height, footer.maxY - ceiling)))
    }

    /// The market's panel: as wide as a port's card, but for a TV's, read from across the room.
    static func marketPanelWidth(for idiom: HUDIdiom) -> CGFloat {
        idiom == .tv ? 820 : portWidth(for: idiom)
    }

    /// The least height the market's panel opens with: its header, the heading and an open good.
    static let marketPanelMinHeight: CGFloat = 360

    /// Where the market's panel opens in place of the `card`: at its top, or higher where less than
    /// the least height would be left below it. A `tall` one, for the largest text, takes the free
    /// area's whole height.
    /// Left of its building it keeps the card's right edge, so that it grows away from it. On Apple TV
    /// it stands at the top right, wherever the card was.
    static func marketPanelOrigin(
        card: CGRect, side: Side, width: CGFloat, area: CGRect, idiom: HUDIdiom = .pad, tall: Bool = false
    ) -> CGPoint {
        if idiom == .tv { return CGPoint(x: max(area.minX, area.maxX - width), y: area.minY) }
        let x = side == .leading ? card.maxX - width : card.minX
        return CGPoint(
            x: clamp(x, length: width, from: area.minX, to: area.maxX),
            y: tall ? area.minY
                : clamp(card.minY, length: min(marketPanelMinHeight, area.height), from: area.minY, to: area.maxY)
        )
    }

    /// Which side of the building the callout ended up on.
    public enum Side: Equatable, Sendable {
        case trailing, leading, below, above
    }

    /// The buildings a selected road's callout should leave visible: those within `neighbourReach`
    /// tiles that are not roads. A road beside other roads would otherwise have no clear side. Other
    /// selections keep the plain placement and get none.
    static func neighbours(of tile: TileCoordinate, in world: World) -> [Building] {
        guard let own = world.occupiedTiles[tile], world.buildings[own]?.kind == .road else { return [] }
        var found: [EntityID: Building] = [:]
        for dy in -neighbourReach ... neighbourReach {
            for dx in -neighbourReach ... neighbourReach {
                let near = TileCoordinate(x: tile.x + dx, y: tile.y + dy)
                if let id = world.occupiedTiles[near], let building = world.buildings[id], building.kind != .road {
                    found[id] = building
                }
            }
        }
        return found.values.sorted { $0.id.raw < $1.id.raw }
    }

    /// The callout's top-left corner for a building centered on `anchor`,
    /// flipped to the other side when the preferred one would leave
    /// `bounds`, then clamped into `bounds`. `avoiding` are the screen
    /// rects of the neighbouring buildings the callout should not hide:
    /// when the preferred side would cover one, the opposite side and then
    /// the two beside the building are tried, and the first that fits
    /// without covering any wins.
    public static func place(
        anchor: CGPoint,
        buildingHalfSize half: CGSize,
        calloutSize size: CGSize,
        bounds: CGRect,
        placement: HUDDock,
        avoiding: [CGRect] = [],
        roomAbove: CGFloat = 0
    ) -> (origin: CGPoint, side: Side) {
        let sides: [Side] = switch placement {
        case .leftRail: [.trailing, .leading, .below, .above]
        case .bottomDock: [.below, .above, .trailing, .leading]
        }
        let candidates = sides.map { candidate($0, anchor: anchor, half: half, size: size, bounds: bounds) }
        // The preferred side or its opposite, as before: used when no side clears every neighbour.
        let fallback = candidates[0].fits ? candidates[0] : candidates[1]
        let clear = avoiding.isEmpty ? nil : candidates.first { candidate in
            candidate.fits && !avoiding.contains { $0.intersects(CGRect(origin: candidate.origin, size: size)) }
        }
        let chosen = clear ?? fallback
        // Down as far as the card still fits. Not from above the building, which that would cover.
        var origin = chosen.origin
        if chosen.side != .above {
            origin.y = max(origin.y, min(bounds.minY + roomAbove, bounds.maxY - size.height))
        }
        return (origin, chosen.side)
    }

    private struct Candidate {
        let side: Side
        let origin: CGPoint
        /// The unclamped origin kept the callout inside `bounds` along the side's own axis.
        let fits: Bool
    }

    private static func candidate(
        _ side: Side, anchor: CGPoint, half: CGSize, size: CGSize, bounds: CGRect
    ) -> Candidate {
        var origin: CGPoint
        let fits: Bool
        switch side {
        case .trailing:
            origin = CGPoint(x: anchor.x + half.width + sideGap, y: anchor.y - size.height / 2)
            fits = origin.x + size.width <= bounds.maxX
        case .leading:
            origin = CGPoint(x: anchor.x - half.width - sideGap - size.width, y: anchor.y - size.height / 2)
            fits = origin.x >= bounds.minX
        case .below:
            origin = CGPoint(x: anchor.x - size.width / 2, y: anchor.y + half.height + belowGap)
            fits = origin.y + size.height <= bounds.maxY
        case .above:
            origin = CGPoint(x: anchor.x - size.width / 2, y: anchor.y - half.height - belowGap - size.height)
            fits = origin.y >= bounds.minY
        }
        origin.x = clamp(origin.x, length: size.width, from: bounds.minX, to: bounds.maxX)
        origin.y = clamp(origin.y, length: size.height, from: bounds.minY, to: bounds.maxY)
        return Candidate(side: side, origin: origin, fits: fits)
    }

    /// Where the HUD's top bar ends: the minimap's top in the dock layout
    /// and the callout's highest edge.
    static func topBarBottom(topInset: CGFloat, layout: HUDLayout) -> CGFloat {
        topInset + layout.margin + layout.controlHeight + 8
    }

    /// The safe area minus the pill row, rail and dock, the minimap's band
    /// while it shows (on a short screen with the rail only the minimap itself,
    /// as a panel), the first-steps card's column (or, collapsed, its
    /// capsule's band) while it shows, and the band of the event chip
    /// under the pill, `leadingChipsHeight` tall. It also clears
    /// `panels`, the stocks tray and banners as the HUD measures them. Spec:
    /// `platform-shells` / Minimap layout, First-hour guide.
    public static func freeArea(
        size: CGSize, insets: EdgeInsets, layout: HUDLayout, showsMinimap: Bool, showsFirstSteps: Bool = false,
        showsOrdersBoard: Bool = false, leadingChipsHeight: CGFloat = 0, panels: [CGRect] = [], calloutWidth: CGFloat? = nil,
        guideCard: CGRect? = nil, building: CGRect? = nil, calloutHeight: CGFloat? = nil
    ) -> CGRect {
        // The open board collapses the first-steps card (`Order board layout`).
        let layout = showsOrdersBoard ? layout.withFirstStepsCollapsed : layout
        let margin = layout.margin
        var top = topBarBottom(topInset: insets.top, layout: layout)
        let left = insets.leading + margin + layout.railInset
        var right = size.width - insets.trailing - margin
        var bottom = size.height - insets.bottom - margin - (layout.placement == .bottomDock ? 74 : 0)
        // The card stacks under the minimap when both sit top-right.
        var rightColumnTop = top
        var panels = panels
        if showsMinimap {
            let minimap = MinimapLayout.frame(in: size, insets: insets, layout: layout)
            switch MinimapLayout.corner(for: layout) {
            case .bottomTrailing:
                // A short screen has no height to spare: the area keeps it, left of the minimap.
                if layout.isCompactHeight {
                    panels.insert(minimap, at: 0)
                } else {
                    bottom = min(bottom, minimap.minY - MinimapLayout.gap)
                }
            case .topTrailing:
                top = max(top, minimap.maxY + MinimapLayout.gap)
                rightColumnTop = top
            }
        }
        if showsFirstSteps {
            if layout.collapsesFirstSteps {
                top = max(top, rightColumnTop + FirstStepsCardView.capsuleTargetHeight(layout: layout) + MinimapLayout.gap)
            } else {
                let column = size.width - insets.trailing - margin - FirstStepsCardView.width - MinimapLayout.gap
                // A building under the card, within its column, takes the room below it, as left of the
                // column its own card would stand far from it. Not if its card would have to scroll.
                let fits = { (guide: CGRect) in bottom - guide.maxY - MinimapLayout.gap >= calloutHeight ?? unscrolledHeight }
                if let guideCard, let building, building.maxX > column, building.minY >= guideCard.maxY, fits(guideCard) {
                    top = max(top, guideCard.maxY + MinimapLayout.gap)
                } else {
                    right = min(right, column)
                }
            }
        }
        if showsOrdersBoard {
            right = min(right, size.width - insets.trailing - margin - OrderBoardLayout.width(for: layout.idiom) - MinimapLayout.gap)
        }
        // The left column's chip draws over the callout, so it starts below them.
        if leadingChipsHeight > 0 {
            top = max(top, topBarBottom(topInset: insets.top, layout: layout) + leadingChipsHeight + MinimapLayout.gap)
        }
        let area = CGRect(x: left, y: top, width: max(0, right - left), height: max(0, bottom - top))
        let calloutWidth = calloutWidth ?? width(for: layout.idiom)
        return panels.reduce(area) { clear($0, of: $1, calloutWidth: calloutWidth) }
    }

    /// The tallest part of `area` below, above or beside `panel` that still
    /// holds the callout; all of `area` when none does, and the panel then
    /// draws over the callout.
    private static func clear(_ area: CGRect, of panel: CGRect, calloutWidth: CGFloat) -> CGRect {
        guard area.intersects(panel) else { return area }
        func part(_ minX: CGFloat, _ minY: CGFloat, _ maxX: CGFloat, _ maxY: CGFloat) -> CGRect {
            CGRect(x: minX, y: minY, width: max(0, maxX - minX), height: max(0, maxY - minY))
        }
        let gap = MinimapLayout.gap
        // `max` takes the last of equals: below the panel wins a tie.
        let parts = [
            part(area.minX, area.minY, panel.minX - gap, area.maxY),
            part(panel.maxX + gap, area.minY, area.maxX, area.maxY),
            part(area.minX, area.minY, area.maxX, panel.minY - gap),
            part(area.minX, panel.maxY + gap, area.maxX, area.maxY)
        ]
        return parts
            .filter { $0.width >= calloutWidth && $0.height >= minHeight }
            .max { $0.height < $1.height } ?? area
    }

    fileprivate static func clamp(_ value: CGFloat, length: CGFloat, from low: CGFloat, to high: CGFloat) -> CGFloat {
        max(low, min(value, high - length))
    }
}

/// Where an open callout's footer settled, so that lines coming and going grow and shrink the card
/// above it. Spec: `platform-shells` / Inspector callout.
struct CalloutHold: Equatable {
    /// What the card settled for; anything else settles it again.
    struct Key: Equatable {
        let tile: TileCoordinate
        let anchor: CGPoint
        let canvas: CGSize
        let isExpanded: Bool
    }

    /// The card settles again when its key or size changes.
    struct Settling: Equatable {
        let key: Key
        let size: CGSize
    }

    let key: Key
    /// The card's lines when it settled.
    let lines: [String]
    /// The message banner up when it settled.
    let banner: SessionBannerFrame?
    let side: InspectorCalloutLayout.Side
    let x: CGFloat
    let bottom: CGFloat
    /// The card's top, where a banner from the top held it down.
    let bannerTop: CGFloat?

    /// The card of this `size` with its bottom edge held, clamped into the room's area.
    func placement(size: CGSize, room: InspectorCalloutLayout.HeldRoom) -> (origin: CGPoint, side: InspectorCalloutLayout.Side) {
        let area = room.area
        let y = room.keepsBottom
            ? min(bottom, area.maxY) - size.height
            : InspectorCalloutLayout.clamp(bottom - size.height, length: size.height, from: area.minY, to: area.maxY)
        let origin = CGPoint(x: InspectorCalloutLayout.clamp(x, length: size.width, from: area.minX, to: area.maxX), y: y)
        return (origin, side)
    }
}

extension CalloutHold {
    /// The card as it `settled`, `height` tall, to hold it there from then on.
    init(
        key: Key, lines: [String], banner: SessionBannerFrame?,
        settled: (origin: CGPoint, side: InspectorCalloutLayout.Side), height: CGFloat
    ) {
        // The card stands right under a banner from the top that was up as it settled.
        let underBanner = banner.map {
            !$0.isAlongBottom && abs(settled.origin.y - $0.frame.maxY - MinimapLayout.gap) < 1
        } ?? false
        self.init(
            key: key, lines: lines, banner: banner, side: settled.side, x: settled.origin.x,
            bottom: settled.origin.y + height, bannerTop: underBanner ? settled.origin.y : nil
        )
    }
}

/// Whether the callout's footer stands in two rows.
struct CalloutFooterWraps: PreferenceKey {
    static let defaultValue = false

    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
}

/// Where the callout stands, for tests to read.
struct CalloutCardFrame: PreferenceKey {
    static var defaultValue: Anchor<CGRect>? {
        nil
    }

    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = value ?? nextValue()
    }
}
