import CityCore
import SwiftUI

/// What the ghost's site reaches, in a capsule just above the ghost's
/// roof that moves with it. Spec: `platform-shells` / Count capsule over
/// the ghost.
struct AreaCountCapsule: View {
    let session: GameSession
    let idiom: HUDIdiom
    var showsMinimap = false
    // The touch placement HUD is iOS's; a test on the Mac asks for its arrows.
    #if os(iOS)
    var hasNudgeArrows = true
    #else
    var hasNudgeArrows = false
    #endif

    var body: some View {
        GeometryReader { safe in
            let layout = HUDLayout.make(size: safe.size, idiom: idiom)
            let insets = safe.hudInsets(for: layout)
            // Full-screen coordinates, the same space the world view projects into.
            GeometryReader { proxy in
                // A view builder takes no plain `_ =`.
                // swiftlint:disable:next redundant_discardable_let
                let _ = session.bodyProbe?(.areaCapsule)
                if let model = session.areaCountCapsule {
                    AtSpot(spot: spot(for: model, on: HUDScreen(size: proxy.size, insets: insets, layout: layout))) {
                        label(model).fixedSize()
                    }
                }
            }
            .ignoresSafeArea()
        }
        .allowsHitTesting(false)
    }

    func spot(for model: AreaCountCapsuleModel, on screen: HUDScreen) -> AreaCountCapsuleLayout.Spot {
        let arrows = showsNudgeArrows
            ? session.arrowCenter(for: model.anchor, viewSize: screen.size, isPhone: screen.layout.isPhone)
            : nil
        return AreaCountCapsuleLayout.spot(
            for: model.item, at: model.anchor, camera: session.camera, on: screen,
            chrome: PlacementChrome(
                showsArrows: arrows != nil, showsMinimap: showsMinimap,
                barHeight: session.isPlacementPending ? session.hud.placementBarHeight : 0,
                controlsHeight: session.hud.placementControlsHeight
            ),
            arrowsAt: arrows
        )
    }

    /// The touch placement HUD's arrows ring a pending placement on iOS. The iPhone
    /// takes them away for the build tray and for a demolish question.
    private var showsNudgeArrows: Bool {
        hasNudgeArrows && session.isPlacementPending
            && !(idiom == .phone && (session.isChoosingBuilding || session.asksDemolishInBar))
    }

    private func label(_ model: AreaCountCapsuleModel) -> some View {
        let metrics = AreaCountCapsuleLayout.metrics(for: idiom)
        return Text(model.text)
            .font(.system(size: metrics.fontSize, weight: .semibold))
            .lineLimit(1)
            .padding(.vertical, metrics.padding.height)
            .padding(.horizontal, metrics.padding.width)
            .foregroundStyle(foreground(model.tone))
            .background { background(model.tone) }
            .accessibilityIdentifier("area.count")
    }

    private func foreground(_ tone: AreaCountCapsuleModel.Tone) -> Color {
        switch tone {
        case .neutral: .primary
        case .low: Color(red: 0.165, green: 0.09, blue: 0)
        case .none, .placing: .white
        }
    }

    @ViewBuilder
    private func background(_ tone: AreaCountCapsuleModel.Tone) -> some View {
        switch tone {
        case .neutral: Capsule().fill(.regularMaterial).shadow(color: .black.opacity(0.15), radius: 4, y: 1)
        case .low: Capsule().fill(Color.orange.opacity(0.88))
        case .none: Capsule().fill(Color.red.opacity(0.85))
        case .placing: Capsule().fill(Color(red: 0.12, green: 0.5, blue: 0.22))
        }
    }
}

/// Lays its view out at its spot, which depends on the view's own size.
private struct AtSpot: Layout {
    let spot: AreaCountCapsuleLayout.Spot

    func sizeThatFits(proposal: ProposedViewSize, subviews _: Subviews, cache _: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        for subview in subviews {
            let frame = spot.frame(of: subview.sizeThatFits(.unspecified))
            subview.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: ProposedViewSize(frame.size)
            )
        }
    }
}

/// Where the count capsule sits and how large it is on each device.
enum AreaCountCapsuleLayout {
    /// How far a workshop's sprite rises above its plot's top corner at
    /// zoom 1, so the capsule clears the roof.
    static let roofLift: CGFloat = 44
    /// Space between the roof and the capsule.
    static let gap: CGFloat = 6

    struct Metrics: Equatable {
        let fontSize: CGFloat
        /// Horizontal and vertical padding.
        let padding: CGSize
    }

    static func metrics(for idiom: HUDIdiom) -> Metrics {
        switch idiom {
        case .phone, .pad: Metrics(fontSize: 13, padding: CGSize(width: 10, height: 4))
        case .mac: Metrics(fontSize: 12, padding: CGSize(width: 9, height: 3))
        case .tv: Metrics(fontSize: 24, padding: CGSize(width: 20, height: 8))
        }
    }

    /// The point the capsule's bottom centre sits on: over the middle of
    /// a `kind` plot at `anchor`, a roof's height above its top corner.
    static func point(above kind: BuildingKind, at anchor: TileCoordinate, camera: Camera, viewSize: CGSize) -> CGPoint {
        point(above: .building(kind), at: anchor, camera: camera, viewSize: viewSize)
    }

    static func point(above item: BuildItem, at anchor: TileCoordinate, camera: Camera, viewSize: CGSize) -> CGPoint {
        let plot = plot(of: item, at: anchor, camera: camera, viewSize: viewSize)
        return CGPoint(x: plot.midX, y: plot.minY - roofLift * CGFloat(camera.zoom) - gap)
    }

    /// Everything that decides where a capsule of any size goes.
    struct Spot {
        /// Where the capsule's bottom centre wants to be.
        let above: CGPoint
        /// Where its top goes instead when there is no room above.
        let below: CGFloat
        /// The box around the placement HUD's buttons.
        let buttons: CGRect?
        /// Quick taps hold the arrows away from the ghost.
        let isHeld: Bool
        /// The screen inside the safe area and the HUD's bars.
        let area: CGRect
        let minimap: CGRect?

        /// A capsule of `size`, shifted rather than cut and kept off the HUD.
        func frame(of size: CGSize) -> CGRect {
            var placed = frame(of: size, in: area)
            guard let minimap, placed.intersects(minimap) else { return placed }
            let beside = minimap.minX - gap - size.width
            if beside >= area.minX {
                placed.origin.x = beside
                return placed
            }
            // No room beside it: the capsule is placed again in the screen without the minimap's band.
            var rest = area
            if minimap.midY < area.midY {
                rest.origin.y = minimap.maxY + gap
                rest.size.height = area.maxY - rest.origin.y
            } else {
                rest.size.height = minimap.minY - gap - area.minY
            }
            return frame(of: size, in: rest)
        }

        /// Above the ghost, or under it, shifted into `area`.
        private func frame(of size: CGSize, in area: CGRect) -> CGRect {
            let bottom = buttons.map { min(above.y, $0.minY - gap) } ?? above.y
            let under = buttons.map { max(below, $0.maxY + gap) } ?? below
            // Held arrows: it waits at the top, over the ghost's roof, rather than go under and come back.
            let waits = isHeld && buttons.map { $0.minY - gap - size.height >= area.minY } == true
            let y = waits || bottom - size.height >= area.minY ? bottom - size.height : under
            return CGRect(
                x: max(min(above.x - size.width / 2, area.maxX - size.width), area.minX),
                y: max(min(y, area.maxY - size.height), area.minY),
                width: size.width, height: size.height
            )
        }
    }

    /// `arrowsAt` is where the arrows are drawn round: off the ghost while a hold keeps them.
    static func spot(
        for kind: BuildingKind, at anchor: TileCoordinate, camera: Camera, on screen: HUDScreen, chrome: PlacementChrome,
        arrowsAt: CGPoint? = nil
    ) -> Spot {
        spot(for: .building(kind), at: anchor, camera: camera, on: screen, chrome: chrome, arrowsAt: arrowsAt)
    }

    static func spot(
        for item: BuildItem, at anchor: TileCoordinate, camera: Camera, on screen: HUDScreen, chrome: PlacementChrome,
        arrowsAt: CGPoint? = nil
    ) -> Spot {
        let plot = plot(of: item, at: anchor, camera: camera, viewSize: screen.size)
        let ghost = PlacementHUDLayout.viewPoint(forTile: anchor, camera: camera, viewSize: screen.size)
        let isPhone = screen.layout.isPhone
        let buttons = chrome.showsArrows
            ? buttonBox(PlacementHUDLayout.controls(center: arrowsAt ?? ghost, on: screen, chrome: chrome), showsActionRow: !isPhone)
            : nil
        // The minimap only takes its corner from the capsule, not its whole side.
        let insets: EdgeInsets = if !isPhone {
            PlacementHUDLayout.clearInsets(
                size: screen.size, insets: screen.insets, layout: screen.layout,
                showsMinimap: false, bottomControlsHeight: chrome.controlsHeight
            )
        } else if chrome.barHeight > 0 {
            PlacementBarLayout.arrowInsets(
                on: screen, showsMinimap: false,
                bar: PlacementBarLayout.frame(on: screen, height: chrome.barHeight), centerX: ghost.x
            )
        } else {
            PlacementBarLayout.clearInsets(on: screen, showsMinimap: false)
        }
        // The iPhone hides its minimap beside the landscape rail.
        let hasMinimap = chrome.showsMinimap && !(isPhone && MinimapLayout.corner(for: screen.layout) == .bottomTrailing)
        return Spot(
            above: point(above: item, at: anchor, camera: camera, viewSize: screen.size),
            below: plot.maxY + gap,
            buttons: buttons,
            isHeld: arrowsAt.map { $0 != ghost } ?? false,
            area: PlacementBarLayout.area(of: screen.size, inside: insets),
            minimap: hasMinimap ? MinimapLayout.frame(in: screen.size, insets: screen.insets, layout: screen.layout) : nil
        )
    }

    private static func plot(of item: BuildItem, at anchor: TileCoordinate, camera: Camera, viewSize: CGSize) -> CGRect {
        let footprint = item.footprint
        return PlacementHUDLayout.plotFrame(anchor: anchor, footprint: footprint, camera: camera, viewSize: viewSize)
    }

    /// The box around the arrows and, where they hang under them, confirm and cancel.
    private static func buttonBox(_ controls: PlacementHUDLayout.Controls, showsActionRow: Bool) -> CGRect {
        var centers = Array(controls.arrows.values)
        if showsActionRow { centers += [controls.row.cancel, controls.row.confirm] }
        let size = PlacementHUDLayout.buttonSize
        return centers.reduce(CGRect.null) { box, center in
            box.union(CGRect(x: center.x - size / 2, y: center.y - size / 2, width: size, height: size))
        }
    }
}
