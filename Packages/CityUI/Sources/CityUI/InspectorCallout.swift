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
    @State private var size = CGSize(width: InspectorCalloutLayout.width, height: 120)
    /// The scrolled content's full height, so its scroll view is no taller.
    @State private var detailsHeight: CGFloat = 0
    /// The scroll view's current height; the rest of `size` is the
    /// header, footer, spacing and padding.
    @State private var scrollHeight: CGFloat = 0
    @State private var hold: CalloutHold?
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
            let bounds = InspectorCalloutLayout.freeArea(
                size: proxy.size, insets: insets, layout: layout, showsMinimap: showsMinimap,
                showsFirstSteps: session.guideCard != nil,
                showsOrdersBoard: session.isOrdersPresented && OrderBoardLayout.presentation(
                    in: proxy.size, insets: insets, layout: layout, showsMinimap: showsMinimap,
                    showsFirstSteps: session.guideCard != nil
                ) == .column,
                leadingChipsHeight: leadingChipsHeight,
                panels: session.hud.panelFrames.map {
                    $0.offsetBy(dx: -proxy.frame(in: .global).minX, dy: -proxy.frame(in: .global).minY)
                },
                calloutWidth: width(holding: port)
            )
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
            let settling = CalloutHold.Settling(key: key, size: size)
            let lines = viewModel.bullets
            let placed = hold.flatMap { $0.key == key ? $0.placement(size: size, bounds: bounds) : nil } ?? fresh(size)
            card(maxHeight: bounds.height, port: port)
                .swapsContentAtOnce(on: tile)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("inspector.callout")
                .anchorPreference(key: CalloutCardFrame.self, value: .bounds) { $0 }
                .background(alignment: .topLeading) { pointer(side: placed.side, anchor: anchor, origin: placed.origin) }
                .onGeometryChange(for: CGSize.self, of: \.size) { size = $0 }
                .onChange(of: settling, initial: true) {
                    // Lines that came or went since the card settled leave its buttons where they are.
                    guard hold?.key != key || hold?.lines == lines else { return }
                    let settled = fresh(size)
                    hold = CalloutHold(
                        key: key, lines: lines, side: settled.side, x: settled.origin.x, bottom: settled.origin.y + size.height
                    )
                }
                .offset(x: placed.origin.x, y: placed.origin.y)
        }
        .ignoresSafeArea()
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
    private func card(maxHeight: CGFloat, port: PortHomeSection?) -> some View {
        // A port that brings goods home keeps only its problem up front; the other lines go under Details.
        let problemLines = viewModel.calloutKeyLines.filter { $0.hasPrefix(InspectorViewModel.marker("inspector.problem")) }
        let keyLines = port == nil ? viewModel.keyLines : problemLines
        let rest = viewModel.bullets.filter { !keyLines.contains($0) && !$0.hasPrefix(InspectorViewModel.marker("inspector.kind")) }
        let room = max(0, maxHeight - (size.height - scrollHeight))
        return VStack(alignment: .leading, spacing: InspectorCalloutLayout.spacing) {
            if let port {
                // Its buttons can outgrow a short screen, so they scroll with the header.
                scrolling(room: room) {
                    VStack(alignment: .leading, spacing: InspectorCalloutLayout.spacing) {
                        header(problemLines, place: port.place)
                        portHome(port)
                        if isExpanded { details(rest) }
                    }
                }
            } else if maxHeight < InspectorCalloutLayout.unscrolledHeight {
                scrolling(room: room) {
                    VStack(alignment: .leading, spacing: InspectorCalloutLayout.spacing) {
                        header(viewModel.calloutKeyLines)
                        details(rest)
                    }
                }
            } else {
                header(viewModel.calloutKeyLines)
                if isExpanded {
                    scrolling(room: room) { details(rest) }
                } else {
                    details(rest)
                }
            }
            footer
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

    /// Picture, title, tier, residents meter, need chips, recipe and key lines.
    private func header(_ keyLines: [String], place: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: InspectorCalloutLayout.spacing) {
            CalloutTitle(
                kind: selectedKind, title: viewModel.title ?? GameText.string("inspector.untitled"), tier: viewModel.tier, place: place
            )
            if let fill = viewModel.residentsFill {
                residentsMeter(fill)
            }
            if !viewModel.needChips.isEmpty {
                NeedChipsView(chips: viewModel.needChips)
            }
            if let recipe = viewModel.recipe {
                RecipeRow(recipe: recipe)
            }
            ForEach(keyLines, id: \.self) { line in
                if let problem = viewModel.problem, line.hasPrefix(InspectorViewModel.marker("inspector.problem")) {
                    ProblemAlert(text: problem)
                } else {
                    InspectorKeyLine(line: line)
                }
            }
        }
    }

    private var selectedKind: BuildingKind? {
        session.world.occupiedTiles[tile].flatMap { session.world.buildings[$0]?.kind }
    }

    /// The other lines and the building's controls, the market among them.
    private func details(_ rest: [String]) -> some View {
        InspectorView(
            viewModel: viewModel,
            lines: isExpanded ? rest : [],
            isFramed: false,
            townMarket: isExpanded ? session.townMarket : nil,
            onCommission: session.commissionArt,
            onPickExport: session.pickExport,
            onStartRoute: { session.beginRouteAuthoring(from: $0) },
            onMarketTrade: session.tradeAtMarket,
            stacksDelivery: layout.idiom == .pad || layout.idiom == .mac,
            onDelivery: session.setRegularDelivery
        )
        .disabled(session.isGameOver)
        .foregroundStyle(.primary.opacity(0.75))
        .frame(maxWidth: .infinity, alignment: .leading)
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
        }
        .font(.caption.weight(.semibold))
        .buttonStyle(CalloutFooterButtonStyle(reach: down))
    }

    private var toggleButton: some View {
        Button(isExpanded ? GameText.string("inspector.less") : GameText.string("inspector.details")) { isExpanded.toggle() }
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

    private func residentsMeter(_ fill: Double) -> some View {
        Capsule()
            .fill(Parchment.ink.opacity(0.18))
            .frame(height: 6)
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    Capsule().fill(Parchment.meter).frame(width: proxy.size.width * fill)
                }
            }
            .accessibilityLabel(GameText.string("a11y.residentsPercent", Int((fill * 100).rounded())))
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
