import CityCore
import CoreGraphics
import Foundation
import SwiftUI

/// The inspector as a callout pinned next to the selected building.
struct InspectorCalloutView<Actions: View>: View {
    let session: GameSession
    let viewModel: InspectorViewModel
    let tile: TileCoordinate
    let layout: HUDLayout
    let showsMinimap: Bool
    @Binding var isExpanded: Bool
    @ViewBuilder let actions: () -> Actions
    @State var size = CGSize(width: InspectorCalloutLayout.width, height: 120)
    /// The scrolled content's full height, so its scroll view is no taller.
    @State private var detailsHeight: CGFloat = 0
    /// The scroll view's current height; the rest of `size` is the
    /// header, footer, spacing and padding.
    @State private var scrollHeight: CGFloat = 0
    @State private var footerHeight: CGFloat = 0
    /// The footer stands in two rows.
    @State private var footerWraps = false
    @State private var hold: CalloutHold?
    @Environment(\.calloutTouchMinimum) private var touchMinimum
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // The safe area is read before it is ignored: inside, the insets
        // read zero, and on Apple TV the callout then ran under the top bar.
        GeometryReader { safe in
            fullScreen(insets: safe.hudInsets(for: layout))
        }
    }

    /// The event chip under the top bar, as the HUD layer shows it.
    private var leadingChipsHeight: CGFloat {
        session.hud.eventChip == nil ? 0 : EventChipLayout.height(layout: layout)
    }

    private func fullScreen(insets: EdgeInsets) -> some View {
        // Full-screen coordinates, the same space the world view projects into.
        GeometryReader { proxy in
            let port = session.portHomeSection
            let (anchor, half) = projection(viewSize: proxy.size)
            let banner = session.hud.messageBanner.map {
                SessionBannerFrame(frame: local($0.frame, in: proxy), isAlongBottom: $0.isAlongBottom)
            }
            let (open, bounds) = freeAreas(in: proxy, insets: insets, width: width(holding: port), banner: banner?.frame)
            let neighbours = neighbourRects(viewSize: proxy.size)
            let roomAbove = InspectorCalloutLayout.roomAbove(viewModel)
            let fresh = { (size: CGSize) in
                InspectorCalloutLayout.place(
                    anchor: anchor,
                    buildingHalfSize: half,
                    calloutSize: size,
                    bounds: bounds,
                    placement: layout.placement,
                    avoiding: neighbours,
                    roomAbove: roomAbove
                )
            }
            let key = CalloutHold.Key(tile: tile, anchor: anchor, canvas: proxy.size, isExpanded: isExpanded)
            let lines = viewModel.frontLines + viewModel.detailLines + [viewModel.problem].compactMap(\.self)
            let keepsList = keepsListUnderBanners(port: port)
            // The card as it settled, while it still is that one, and the room its held footer leaves it.
            let held = hold.flatMap { hold in
                hold.key != key ? nil : (hold: hold, room: InspectorCalloutLayout.heldRoom(
                    under: footer(of: hold, width: width(holding: port)), banner: banner, open: open, clearOfBanner: bounds,
                    keepsList: keepsList, settledTop: keepsList ? hold.bannerTop : nil
                ))
            }
            let placed = held.map { $0.hold.placement(size: size, room: $0.room) } ?? fresh(size)
            if showsMarketPanel {
                marketPanel(in: proxy, insets: insets, banner: banner, placed: placed)
            } else {
                let scroll = scrolled(port: port, areaHeight: held?.room.area.height ?? bounds.height)
                // The card's height with all of its list, whatever a held footer leaves of it now.
                let hidden = scroll == .nothing ? 0 : max(0, detailsHeight - scrollHeight)
                let full = CGSize(width: size.width, height: size.height + hidden)
                card(maxHeight: held?.room.maxHeight ?? bounds.height, scroll: scroll, port: port)
                    // It sits over the map: at the larger sizes its footer left the screen.
                    .hudChromeTypeSize()
                    .swapsContentAtOnce(on: tile)
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("inspector.callout")
                    .anchorPreference(key: CalloutCardFrame.self, value: .bounds) { $0 }
                    .background(alignment: .topLeading) { pointer(side: placed.side, anchor: anchor, origin: placed.origin) }
                    .onGeometryChange(for: CGSize.self, of: \.size) { size = $0 }
                    .onChange(of: CalloutHold.Settling(key: key, size: full), initial: true) {
                        // Lines and banners that came or went since the card settled leave its buttons where they are.
                        guard hold?.key != key || (hold?.lines == lines && hold?.banner == banner) else { return }
                        let fitted = CGSize(width: full.width, height: min(full.height, bounds.height))
                        let settled = fresh(fitted)
                        // The card stands right under a banner from the top that was up as it settled.
                        let underBanner = banner.map {
                            !$0.isAlongBottom && abs(settled.origin.y - $0.frame.maxY - MinimapLayout.gap) < 1
                        } ?? false
                        hold = CalloutHold(
                            key: key, lines: lines, banner: banner, side: settled.side, x: settled.origin.x,
                            bottom: settled.origin.y + fitted.height, bannerTop: underBanner ? settled.origin.y : nil
                        )
                    }
                    .offset(x: placed.origin.x, y: placed.origin.y)
            }
        }
        .ignoresSafeArea()
    }

    /// The free area for a card or panel `width` wide, without the message `banner` and clear of it.
    func freeAreas(
        in proxy: GeometryProxy, insets: EdgeInsets, width: CGFloat, banner: CGRect?
    ) -> (open: CGRect, bounds: CGRect) {
        let open = freeArea(in: proxy, insets: insets, width: width, banner: nil)
        return (open, banner == nil ? open : freeArea(in: proxy, insets: insets, width: width, banner: banner))
    }

    /// The free area for a card or panel `width` wide, clear of the HUD's panels and of the message
    /// `banner`.
    private func freeArea(in proxy: GeometryProxy, insets: EdgeInsets, width: CGFloat, banner: CGRect?) -> CGRect {
        let showsFirstSteps = session.guideCard != nil
        return InspectorCalloutLayout.freeArea(
            size: proxy.size, insets: insets, layout: layout, showsMinimap: showsMinimap,
            showsFirstSteps: showsFirstSteps,
            showsOrdersBoard: session.isOrdersPresented && OrderBoardLayout.presentation(
                in: proxy.size, insets: insets, layout: layout, showsMinimap: showsMinimap,
                showsFirstSteps: showsFirstSteps
            ) == .column,
            leadingChipsHeight: leadingChipsHeight,
            panels: session.hud.panelFrames.map { local($0, in: proxy) } + [banner].compactMap(\.self),
            calloutWidth: width
        )
    }

    /// A measured frame in the callout's own coordinates.
    private func local(_ frame: CGRect, in proxy: GeometryProxy) -> CGRect {
        let origin = proxy.frame(in: .global).origin
        return frame.offsetBy(dx: -origin.x, dy: -origin.y)
    }

    private func footer(of hold: CalloutHold, width: CGFloat) -> InspectorCalloutLayout.HeldFooter {
        let height = footerHeight + InspectorCalloutLayout.padding.height
        return InspectorCalloutLayout.HeldFooter(
            frame: CGRect(x: hold.x, y: hold.bottom - height, width: width, height: height),
            wraps: footerWraps, touchMinimum: touchMinimum
        )
    }

    /// The list holds buttons that act at once, so a banner lies over it rather than moving its rows.
    /// Not on Apple TV, where the focus moves with its button and a covered one can't be seen, nor
    /// after the game, when the buttons are off and the banner never goes.
    private func keepsListUnderBanners(port: PortHomeSection?) -> Bool {
        #if os(tvOS)
        return false
        #else
        let detailButtons = isExpanded && viewModel.routeStartPort != nil
        return !session.isGameOver && (port?.hasButtons == true || viewModel.hasControls || detailButtons)
        #endif
    }

    /// What of the card scrolls when it outgrows its room.
    private enum Scrolled {
        /// A port's section, with the header: its buttons can outgrow a short screen.
        case port
        case headerAndDetails, details, nothing
    }

    private func scrolled(port: PortHomeSection?, areaHeight: CGFloat) -> Scrolled {
        if port != nil { return .port }
        if areaHeight < InspectorCalloutLayout.unscrolledHeight { return .headerAndDetails }
        return isExpanded && hasDetails ? .details : .nothing
    }

    private func width(holding port: PortHomeSection?) -> CGFloat {
        port == nil ? InspectorCalloutLayout.width(for: layout.idiom) : InspectorCalloutLayout.portWidth(for: layout.idiom)
    }

    /// The building's center and half extent on screen, from its footprint.
    private func projection(viewSize: CGSize) -> (CGPoint, CGSize) {
        guard let id = session.world.occupiedTiles[tile], let building = session.world.buildings[id] else {
            return (PlacementHUDLayout.viewPoint(forTile: tile, camera: session.world.camera, viewSize: viewSize), .zero)
        }
        return projection(of: building, viewSize: viewSize)
    }

    private func projection(of building: Building, viewSize: CGSize) -> (CGPoint, CGSize) {
        let camera = session.world.camera
        let footprint = building.footprint
        let first = PlacementHUDLayout.viewPoint(forTile: building.anchor, camera: camera, viewSize: viewSize)
        let last = PlacementHUDLayout.viewPoint(
            forTile: TileCoordinate(x: building.anchor.x + footprint.width - 1, y: building.anchor.y + footprint.height - 1),
            camera: camera,
            viewSize: viewSize
        )
        let span = CGFloat(footprint.width + footprint.height) / 2 * CGFloat(camera.zoom)
        return (
            CGPoint(x: (first.x + last.x) / 2, y: (first.y + last.y) / 2),
            CGSize(width: span * 32, height: span * 16)
        )
    }

    /// Screen rects of the buildings near the selection, taller than their footprint for the roof and
    /// the status icon above it.
    private func neighbourRects(viewSize: CGSize) -> [CGRect] {
        let zoom = CGFloat(session.world.camera.zoom)
        let headroom = 40 * zoom + 24
        return InspectorCalloutLayout.neighbours(of: tile, in: session.world).map { building in
            let (center, half) = projection(of: building, viewSize: viewSize)
            return CGRect(
                x: center.x - half.width, y: center.y - half.height - headroom,
                width: half.width * 2, height: half.height * 2 + headroom
            )
        }
    }

    /// The details, such as the town center market, scroll when the
    /// callout would outgrow `maxHeight`, so Less and Demolish stay on
    /// screen. In a short free area the header scrolls with them.
    private func card(maxHeight: CGFloat, scroll: Scrolled, port: PortHomeSection?) -> some View {
        let room = max(InspectorCalloutLayout.minListHeight, maxHeight - (size.height - scrollHeight))
        return VStack(alignment: .leading, spacing: InspectorCalloutLayout.spacing) {
            if let port {
                scrolling(room: room) {
                    VStack(alignment: .leading, spacing: InspectorCalloutLayout.spacing) {
                        header(place: port.place)
                        portHome(port)
                        details
                    }
                }
            } else if scroll == .headerAndDetails {
                scrolling(room: room) {
                    VStack(alignment: .leading, spacing: InspectorCalloutLayout.spacing) {
                        header()
                        details
                    }
                }
            } else {
                header()
                if scroll == .details {
                    scrolling(room: room) { details }
                } else {
                    details
                }
            }
            if hasMarketButton {
                MarketButton(session: session)
            }
            footer
                .onGeometryChange(for: CGFloat.self, of: \.size.height) { footerHeight = $0 }
                .onPreferenceChange(CalloutFooterWraps.self) { wraps in
                    MainActor.assumeIsolated { footerWraps = wraps }
                }
        }
        .padding(.horizontal, InspectorCalloutLayout.padding.width)
        .padding(.vertical, InspectorCalloutLayout.padding.height)
        .frame(width: width(holding: port), alignment: .leading)
        .fadingUnstyledButtons()
        .parchmentPanel()
    }

    private func portHome(_ port: PortHomeSection) -> some View {
        PortHomeSectionView(section: port) { good in
            session.bringHome(good)
        } onStop: { route in
            session.stopHomeRoute(route)
        } onShow: { showMe in
            session.showSite(showMe, animated: !reduceMotion)
        }
        .disabled(session.isGameOver)
    }

    /// The scroll view takes what the rest of the card leaves, and no more
    /// than its content needs.
    private func scrolling(room: CGFloat, @ViewBuilder content: () -> some View) -> some View {
        ScrollView {
            content()
                .onGeometryChange(for: CGFloat.self, of: \.size.height) { detailsHeight = $0 }
        }
        .frame(maxHeight: min(detailsHeight, room))
        .onGeometryChange(for: CGFloat.self, of: \.size.height) { scrollHeight = $0 }
        // tvOS scroll views draw outside their bounds for focus effects.
        .clipped()
    }

    /// Picture, title, tier, meters, need chips, recipe, the front lines and the problem.
    private func header(place: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: InspectorCalloutLayout.spacing) {
            CalloutTitle(
                kind: selectedKind, title: viewModel.title ?? GameText.string("inspector.untitled"), tier: viewModel.tier, place: place
            )
            if let fill = viewModel.residentsFill {
                meter(fill, label: GameText.string("a11y.residentsPercent", Int((fill * 100).rounded())))
            }
            if let fill = viewModel.buildProgress, let label = viewModel.buildProgressLabel {
                meter(fill, label: label)
            }
            if !viewModel.needChips.isEmpty {
                NeedChipsView(chips: viewModel.needChips)
            }
            if let recipe = viewModel.recipe {
                RecipeRow(recipe: recipe)
            }
            ForEach(viewModel.frontLines, id: \.self) { InspectorKeyLine(line: $0) }
            if let problem = viewModel.problem {
                ProblemAlert(text: problem)
            }
        }
    }

    private var selectedKind: BuildingKind? {
        session.world.occupiedTiles[tile].flatMap { session.world.buildings[$0]?.kind }
    }

    /// The building's controls and, with Details, the rest of it.
    private var details: some View {
        InspectorView(
            viewModel: viewModel,
            showsDetails: isExpanded,
            isFramed: false,
            townMarket: session.cardMarket,
            onCommission: session.commissionArt,
            onPickExport: session.pickExport,
            onOrderShip: session.orderShip,
            onStartRoute: { session.beginRouteAuthoring(from: $0) },
            onMarketTrade: session.tradeAtMarket,
            stacksDelivery: layout.idiom == .pad || layout.idiom == .mac,
            onDelivery: session.setRegularDelivery
        )
        .disabled(session.isGameOver)
        .foregroundStyle(.primary.opacity(0.75))
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var hasDetails: Bool {
        viewModel.showsDetails(with: session.cardMarket)
    }

    /// Details or Less, the actions, and Demolish. A paid demolish such as
    /// "Clear ruins — $15" is too long to share the row on an iPad, so it
    /// moves to a row of its own rather than wrap.
    /// Their touch areas grow downwards, past the card's edge, clear of the buttons among the
    /// details. In two rows, Actions is above Demolish and grows upwards.
    /// A Demolish that goes at once (roads, ruins, fires) stays inside the card instead, where a
    /// near miss can't reach it. It grows upwards, over text: those have no buttons of their own.
    private var footer: some View {
        let spacing = InspectorCalloutLayout.spacing
        let inset = InspectorCalloutLayout.padding.height
        let asks = session.demolishConfirmation(at: tile) != nil
        let down = CalloutTouchReach(grows: .bottom, nearGap: spacing)
        let oneRow = asks ? down : CalloutTouchReach(grows: .top, nearGap: inset)
        let ownRow = asks
            ? CalloutTouchReach(grows: .bottom, nearGap: spacing / 2)
            : CalloutTouchReach(grows: .top, nearGap: inset, limit: spacing)
        let aboveDemolish = CalloutTouchReach(grows: .top, nearGap: asks ? spacing / 2 : 0)
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                toggleButton
                Spacer(minLength: 0)
                actions()
                demolishButton
                    .buttonStyle(CalloutFooterButtonStyle(reach: oneRow))
            }
            VStack(alignment: .trailing, spacing: spacing) {
                HStack(spacing: 8) {
                    toggleButton
                    Spacer(minLength: 0)
                    actions()
                        .buttonStyle(CalloutFooterButtonStyle(reach: aboveDemolish))
                }
                demolishButton
                    .buttonStyle(CalloutFooterButtonStyle(reach: ownRow))
            }
            .preference(key: CalloutFooterWraps.self, value: true)
        }
        .font(.caption.weight(.semibold))
        .buttonStyle(CalloutFooterButtonStyle(reach: down))
    }

    @ViewBuilder
    private var toggleButton: some View {
        if hasDetails {
            Button(isExpanded ? GameText.string("inspector.less") : GameText.string("inspector.details")) { isExpanded.toggle() }
        }
    }

    @ViewBuilder
    private var demolishButton: some View {
        if viewModel.rival == nil {
            Button(viewModel.demolish?.title ?? GameText.string("tool.demolish"), role: .destructive, action: session.demolishSelection)
                .foregroundStyle(Parchment.alert)
                .lineLimit(1)
                .disabled(session.isGameOver || viewModel.demolish?.isEnabled == false)
        }
    }

    private func meter(_ fill: Double, label: String) -> some View {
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

    /// A diamond on the edge facing the building.
    private func pointer(side: InspectorCalloutLayout.Side, anchor: CGPoint, origin: CGPoint) -> some View {
        let alongY = min(max(anchor.y - origin.y - 6, 10), size.height - 22)
        let alongX = min(max(anchor.x - origin.x - 6, 10), size.width - 22)
        let offset = switch side {
        case .trailing: CGSize(width: -6, height: alongY)
        case .leading: CGSize(width: size.width - 6, height: alongY)
        case .below: CGSize(width: alongX, height: -6)
        case .above: CGSize(width: alongX, height: size.height - 6)
        }
        return Rectangle()
            .fill(Parchment.paper)
            .overlay(Rectangle().strokeBorder(Parchment.edge, lineWidth: Parchment.edgeWidth))
            .frame(width: 12, height: 12)
            .rotationEffect(.degrees(45))
            .offset(offset)
    }
}
