import CityCore
import SwiftUI

/// iOS-only views for the touch-first placement flow: the nudge HUD, the
/// tile menu dialog and the first-run hint. On iPhone the HUD is the arrows
/// alone, beside the placement bar. macOS keeps palette, hover and
/// click, so on the Mac every entry point here renders nothing.
/// Spec: `rendering-2_5d` / Placement HUD, Tile context menu on long-press.
extension CityRootView {
    /// The nudge arrows and checkmark. A sibling of the world view inside
    /// the root `ZStack` so both share the full-screen coordinate space.
    var touchPlacementHUD: some View {
        #if os(iOS)
        PlacementHUDOverlay(session: session)
        #else
        EmptyView()
        #endif
    }

    /// "Actions" in the inspector callout: the same menu as a long-press, for
    /// players who never find the gesture.
    @ViewBuilder
    var inspectorActionsButton: some View {
        #if os(iOS)
        if session.offersTileMenu, let tile = session.selectedTile {
            Button(GameText.string("touch.actions")) {
                session.tileMenuRequest = TileMenuRequest(tile: tile)
            }
        }
        #else
        EmptyView()
        #endif
    }
}

extension View {
    /// Attaches the tile menu dialog and the first-run hint on iOS.
    func touchPlacementDialogs(session: GameSession, isTrayOpen: Bool, hintInset: CGFloat) -> some View {
        #if os(iOS)
        modifier(TouchPlacementDialogs(session: session, isTrayOpen: isTrayOpen, hintInset: hintInset))
        #else
        self
        #endif
    }
}

#if os(iOS)
private struct TouchPlacementDialogs: ViewModifier {
    let session: GameSession
    let isTrayOpen: Bool
    let hintInset: CGFloat
    private let coachmarks: CoachmarkStore
    @State private var hintVisible: Bool

    init(session: GameSession, isTrayOpen: Bool, hintInset: CGFloat) {
        let coachmarks = session.coachmarks()
        self.session = session
        self.isTrayOpen = isTrayOpen
        self.hintInset = hintInset
        self.coachmarks = coachmarks
        _hintVisible = State(initialValue: coachmarks.shouldShowTouchPlacementHint)
    }

    func body(content: Content) -> some View {
        content
            .confirmationDialog(
                GameText.string("touch.tileActions"),
                isPresented: Binding(
                    get: { session.tileMenuRequest != nil },
                    set: { if !$0 { session.tileMenuRequest = nil } }
                ),
                titleVisibility: .hidden,
                presenting: session.tileMenuRequest
            ) { request in
                ForEach(session.tileMenuViewModel(for: request.tile).items, id: \.self) { item in
                    menuButton(item, tile: request.tile)
                }
            }
            .onAppear { session.showPinchZoomHintIfNew(using: coachmarks) }
            .onChange(of: isTrayOpen) { _, isOpen in
                if coachmarks.noteBuildTray(isOpen: isOpen) { hintVisible = false }
            }
            .overlay(alignment: .bottom) {
                if CoachmarkLayout.showsHint(
                    isUnanswered: hintVisible, isHidden: session.hidesTouchHint,
                    isPhone: session.showsPhonePanels, isCardOpen: session.isBuildingCardOpen
                ) {
                    CoachmarkView(idiom: session.panelIdiom) {
                        coachmarks.dismissTouchPlacementHint()
                        hintVisible = false
                    }
                    .padding(.bottom, hintInset)
                }
            }
    }

    @ViewBuilder
    private func menuButton(_ item: TileMenuItem, tile: TileCoordinate) -> some View {
        switch item {
        case let .build(kind, enabled, _):
            Button(item.title) { session.applyMenuChoice(.build(kind), at: tile) }
                .disabled(!enabled)
        case .demolish, .demolishPaid:
            Button(item.title, role: .destructive) { session.applyMenuChoice(.demolish, at: tile) }
        case .dismiss:
            Button(item.title, role: .cancel) { session.applyMenuChoice(.dismiss, at: tile) }
        }
    }
}

private struct CoachmarkView: View {
    let idiom: HUDIdiom
    let dismiss: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "hand.tap")
            // A sentence, not a HUD label: it wraps, where German is too long for a narrow phone.
            Text(l10n: CoachmarkLayout.hintKey(idiom: idiom))
                .font(.callout)
                .lineLimit(2)
                .minimumScaleFactor(0.6)
            Button(action: dismiss) {
                Text(l10n: "touch.gotIt").hudOneLine()
            }
            .buttonStyle(.borderedProminent)
        }
        .hudChromeTypeSize()
        .padding(12)
        .background(.thinMaterial, in: Capsule())
        .padding(.horizontal, 16)
    }
}

/// Why the checkmark is orange, under confirm and cancel while the ghost
/// can't be placed. Styled like `PlacementRejectionBanner`.
private struct PlacementReasonCapsule: View {
    let message: String

    var body: some View {
        Text(message)
            .font(.caption.weight(.semibold))
            .foregroundStyle(.white)
            .lineLimit(2)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            // A rounded rectangle, not a capsule, so a wrapped German
            // reason keeps its shape.
            .background(Color.red.opacity(0.85), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .frame(maxWidth: PlacementHUDLayout.reasonMaxWidth)
            .fixedSize(horizontal: false, vertical: true)
            .allowsHitTesting(false)
            .accessibilityLabel(GameText.string("a11y.cantPlace", message))
    }
}

private struct PlacementHUDOverlay: View {
    let session: GameSession
    @State private var reasonSize: CGSize = .zero
    @AppStorage private var showsMinimap: Bool
    @State private var hold = ArrowHold()
    @GestureState private var fingerDown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(session: GameSession) {
        self.session = session
        _showsMinimap = MinimapPreference.storage(idiom: HUDMetrics.idiom)
    }

    var body: some View {
        if let hud = session.placementHUD {
            // The safe area is read before it is ignored: inside, the
            // insets read zero.
            GeometryReader { safe in
                let layout = HUDMetrics.layout(for: safe.size)
                if layout.isPhone {
                    // A demolish question is answered before the building moves on.
                    if !session.asksDemolishInBar { barArrows(hud, insets: safe.hudInsets(for: layout), layout: layout) }
                } else {
                    overlay(hud, insets: safe.hudInsets(for: layout), layout: layout)
                }
            }
            .task(id: [hold.taps, fingerDown ? 1 : 0]) {
                try? await Task.sleep(for: ArrowHold.delay)
                guard !Task.isCancelled else { return }
                hold.lapse(fingerDown: fingerDown)
            }
            // The next placement starts with its controls on its own ghost, and a
            // drag whose arrow left the screen with them is over.
            .onDisappear {
                hold = ArrowHold()
                session.endDrag()
            }
        }
    }

    /// The iPhone's arrows: its placement bar holds cancel, check and the
    /// reason, and the map moves so that the bar leaves the ghost visible.
    private func barArrows(_ hud: PlacementHUDViewModel, insets: EdgeInsets, layout: HUDLayout) -> some View {
        GeometryReader { proxy in
            let size = proxy.size
            let screen = HUDScreen(size: size, insets: insets, layout: layout)
            // Held against where the map is heading, so that a glide the game starts is not a pan.
            let camera = session.settledCamera
            let center = hold.center(
                for: hud.anchor, camera: camera, viewSize: size,
                ghostAt: PlacementHUDLayout.viewPoint(forTile: hud.anchor, camera: session.world.camera, viewSize: size)
            )
            let barHeight = session.hud.placementBarHeight
            // Room for a reason line, so that a nudge onto a refused tile does not lift the arrows.
            let reservedBar = max(barHeight, PlacementBarLayout.rowHeight + PlacementHUDLayout.reservedReasonHeight)
            let controls = PlacementHUDLayout.controls(
                center: center, viewSize: size,
                insets: PlacementBarLayout.arrowInsets(
                    on: screen, showsMinimap: showsMinimap, bar: PlacementBarLayout.frame(on: screen, height: reservedBar),
                    centerX: center.x
                ),
                reasonSize: nil, showsActionRow: false
            )
            let keepClear = {
                let before = session.settledCamera
                session.keepGhostClearOfBar(on: screen, showsMinimap: showsMinimap, animated: !reduceMotion)
                hold.follow(from: before, to: session.settledCamera, viewSize: size)
            }
            ZStack {
                arrows(hud, at: controls.arrows, center: center, camera: camera, viewSize: size, pans: true)
            }
            // Only what can bring the ghost under the bar moves the map, so a pan by hand stays.
            .onChange(of: hud.anchor, initial: true) { keepClear() }
            // Another kind from the tray may have a larger plot on the same tile.
            .onChange(of: session.pendingPlacement?.kind) { keepClear() }
            .onChange(of: session.isChoosingBuilding) {
                let before = session.settledCamera
                session.showPendingBuildingWithBar(animated: !reduceMotion)
                hold.follow(from: before, to: session.settledCamera, viewSize: size)
            }
            .onChange(of: screen) { keepClear() }
            .onChange(of: showsMinimap) { keepClear() }
            .onChange(of: barHeight) { old, new in
                if new > old { keepClear() }
            }
        }
        .ignoresSafeArea()
    }

    @ViewBuilder
    private func arrows(
        _ hud: PlacementHUDViewModel, at positions: [NudgeDirection: CGPoint], center: CGPoint, camera: Camera, viewSize: CGSize,
        pans: Bool = false
    ) -> some View {
        // In the arrows' order, so that a shield stays the same view while a drag holds it.
        let guarded = PlacementHUDLayout.guarded(hud.arrows.compactMap { positions[$0] })
        ForEach(guarded.indices, id: \.self) { nearMissShield(guarded[$0], pans: pans) }
        ForEach(hud.arrows, id: \.self) { direction in
            if let position = positions[direction] {
                hudButton(Self.symbol(for: direction), label: direction.spokenLabel) {
                    hold.nudge(direction, on: hud, at: center, camera: camera, viewSize: viewSize, animated: !reduceMotion)
                }
                .disabled(!hud.isEnabled(direction))
                // Outside `disabled`, so that a drag from a disabled arrow pans too.
                .modifier(ArrowPan(session: session, isOn: pans))
                .position(position)
            }
        }
    }

    private func overlay(_ hud: PlacementHUDViewModel, insets: EdgeInsets, layout: HUDLayout) -> some View {
        GeometryReader { proxy in
            let camera = session.world.camera
            let center = hold.center(
                for: hud.anchor, camera: camera, viewSize: proxy.size,
                ghostAt: PlacementHUDLayout.viewPoint(forTile: hud.anchor, camera: camera, viewSize: proxy.size)
            )
            // Confirm and cancel sit side by side under the ghost so the
            // building being placed stays visible. All buttons move inward
            // when the ghost nears an edge or one of the HUD's bars.
            let controls = PlacementHUDLayout.controls(
                center: center, viewSize: proxy.size,
                insets: PlacementHUDLayout.clearInsets(
                    size: proxy.size, insets: insets, layout: layout, showsMinimap: showsMinimap,
                    bottomControlsHeight: session.hud.placementControlsHeight
                ),
                reasonSize: hud.reason == nil ? nil : reasonSize
            )
            let row = controls.row
            ZStack {
                let guarded = PlacementHUDLayout.guarded([row.confirm, row.cancel])
                ForEach(guarded.indices, id: \.self) { nearMissShield(guarded[$0]) }
                arrows(hud, at: controls.arrows, center: center, camera: camera, viewSize: proxy.size)
                hudButton("checkmark", label: GameText.string("touch.place"), tint: hud.isValid ? .green : .orange, action: hud.confirm)
                    .position(row.confirm)
                hudButton("xmark", label: GameText.string("common.cancel"), tint: .red, action: hud.cancel)
                    .position(row.cancel)
                if let reason = hud.reason {
                    PlacementReasonCapsule(message: reason)
                        .onGeometryChange(for: CGSize.self, of: \.size) { reasonSize = $0 }
                        .position(row.reason)
                }
            }
        }
        .ignoresSafeArea()
    }

    private var trackingFinger: some Gesture {
        DragGesture(minimumDistance: 0).updating($fingerDown) { _, down, _ in down = true }
    }

    private func nearMissShield(_ area: CGRect, pans: Bool = false) -> some View {
        Color.clear
            .frame(width: area.width, height: area.height)
            .contentShape(Rectangle())
            .onTapGesture {}
            .simultaneousGesture(trackingFinger)
            .modifier(ArrowPan(session: session, isOn: pans))
            .accessibilityHidden(true)
            .position(x: area.midX, y: area.midY)
    }

    private static func symbol(for direction: NudgeDirection) -> String {
        switch direction {
        case .ne: "arrow.up.right"
        case .se: "arrow.down.right"
        case .sw: "arrow.down.left"
        case .nw: "arrow.up.left"
        }
    }

    private func hudButton(
        _ symbol: String,
        label: String,
        tint: Color = .accentColor,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.title3.weight(.bold))
                .frame(width: PlacementHUDLayout.buttonSize, height: PlacementHUDLayout.buttonSize)
                .background(.thinMaterial, in: Circle())
                .overlay(Circle().stroke(tint, lineWidth: 2))
                .foregroundStyle(tint)
        }
        .buttonStyle(.plain)
        .simultaneousGesture(trackingFinger)
        .accessibilityLabel(label)
    }
}

/// On the iPhone a drag from an arrow, or from the ring around it, pans the map.
private struct ArrowPan: ViewModifier {
    let session: GameSession
    let isOn: Bool
    /// SwiftUI resets it when the drag ends and when it is cancelled.
    @GestureState private var isDragging = false

    func body(content: Content) -> some View {
        content
            .simultaneousGesture(
                // In screen points, for the arrow moves with the map.
                DragGesture(minimumDistance: CityRootView.touchSlop, coordinateSpace: .global)
                    .updating($isDragging) { _, isDragging, _ in isDragging = true }
                    .onChanged { session.panFromArrow(by: $0.translation, slop: CityRootView.touchSlop) },
                including: isOn ? .all : .subviews
            )
            .onChange(of: isDragging) { _, isDragging in
                // A turn later: the arrow's button fires on the same release and must see the pan.
                if !isDragging { Task { session.endDrag() } }
            }
    }
}
#endif
