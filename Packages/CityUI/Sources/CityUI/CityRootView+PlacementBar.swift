import CityCore
import SwiftUI

/// The iPhone swaps its build controls for the placement bar while a
/// building waits for confirmation. Every other idiom keeps its controls.
/// Spec: `platform-shells` / Placement bar on iPhone.
extension CityRootView {
    func showsPlacementBar(layout: HUDLayout) -> Bool {
        layout.isPhone && session.showsPendingBar
    }

    @ViewBuilder
    func bottomControls(layout: HUDLayout, railInset: CGFloat, worldViewSize: CGSize) -> some View {
        if showsPlacementBar(layout: layout) {
            placementBar(layout: layout)
                .panelTransition(.slide(.bottom))
        } else if layout.isPhone {
            buildControls(layout: layout, railInset: railInset, worldViewSize: worldViewSize)
                .panelTransition(.slide(layout.placement == .leftRail ? .leading : .bottom))
        } else {
            buildControls(layout: layout, railInset: railInset, worldViewSize: worldViewSize)
        }
    }

    private func placementBar(layout: HUDLayout) -> some View {
        VStack {
            Spacer(minLength: 0)
            HStack(spacing: 0) {
                Spacer(minLength: 0)
                PlacementBarHost(session: session) { session.buildRail.chooseAnother(in: session) }
                    .frame(maxWidth: layout.placement == .leftRail ? PlacementBarLayout.landscapeWidth : .infinity)
                    .measuringBottomControls()
            }
        }
    }
}

/// The bar fed from the session, saying each refusal aloud.
private struct PlacementBarHost: View {
    let session: GameSession
    let chooseAnother: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if let content = session.placementBar {
            PlacementBarView(content: content) {
                session.confirmFromPlacementBar(showsFirst: !isVoiceOverRunning, animated: !reduceMotion)
                // A refused check leaves the bar as it was, so VoiceOver hears the reason again.
                if let reason = session.placementBar?.reason { announce(reason) }
            } cancel: {
                session.cancelFromPlacementBar()
            } chooseAnother: {
                chooseAnother()
            }
            .equatable()
            .onGeometryChange(for: CGFloat.self, of: \.size.height) { session.hud.placementBarHeight = $0 }
            .onChange(of: content.reason, initial: true) { _, reason in
                if let reason { announce(reason) }
            }
        }
    }

    /// Asked at the tap: the equatable bar keeps the closure it was first given.
    private var isVoiceOverRunning: Bool {
        #if os(iOS)
        UIAccessibility.isVoiceOverRunning
        #else
        false
        #endif
    }

    private func announce(_ reason: String) {
        AccessibilityNotification.Announcement(GameText.string("a11y.cantPlace", reason)).post()
    }
}

extension View {
    /// On iPhone, animates the swap between the build controls and the
    /// placement bar, and shields the bottom edge right after it.
    func placementBarSwap(_ hud: HUDViewModel, layout: HUDLayout, isShowing: Bool, controlsHeight: CGFloat) -> some View {
        overlay {
            if layout.isPhone { BarShields(hud: hud, controlsHeight: controlsHeight) }
        }
        .panelAnimation(value: isShowing)
    }
}

/// Swallows taps after the bars swap: the whole bottom edge for a moment, and
/// longer where the bar's buttons were. VoiceOver activates a button by its
/// element rather than by a tap, so it gets no shield.
private struct BarShields: View {
    let hud: HUDViewModel
    let controlsHeight: CGFloat
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    var body: some View {
        if !voiceOver {
            ZStack {
                BarSwapShield(hud: hud, controlsHeight: controlsHeight)
                // On top, so that an early tap there starts its wait again.
                SpotShield(hud: hud)
            }
        }
    }
}

/// Swallows taps where the check and the cross were.
private struct SpotShield: View {
    let hud: HUDViewModel
    @State private var isUp = false

    var body: some View {
        GeometryReader { proxy in
            let origin = proxy.frame(in: .global).origin
            if isUp {
                ForEach(hud.spotShield.spots.indices, id: \.self) { index in
                    let spot = hud.spotShield.spots[index]
                    Color.clear
                        .frame(width: spot.width, height: spot.height)
                        .contentShape(Rectangle())
                        .onTapGesture { hud.spotShield.tap(at: Date()) }
                        .accessibilityHidden(true)
                        .position(x: spot.midX - origin.x, y: spot.midY - origin.y)
                }
            }
        }
        .ignoresSafeArea()
        .task(id: hud.spotShield.until) {
            let left = hud.spotShield.until.timeIntervalSinceNow
            isUp = left > 0
            guard isUp else { return }
            try? await Task.sleep(for: .seconds(left))
            if !Task.isCancelled { isUp = false }
        }
    }
}

/// Swallows taps along the bottom edge for a moment after the bars swap, or over the whole
/// screen after the tray left a waiting building.
private struct BarSwapShield: View {
    let hud: HUDViewModel
    let controlsHeight: CGFloat
    @State private var isUp = false

    var body: some View {
        ZStack {
            if isUp {
                Color.clear
                    .frame(height: hud.swapShieldsScreen ? nil : max(hud.placementBarHeight, controlsHeight))
                    .contentShape(Rectangle())
                    .onTapGesture {}
                    .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .task(id: hud.barsSwappedAt) {
            guard let swappedAt = hud.barsSwappedAt else { return }
            let left = BarSwapGuard.duration - Date().timeIntervalSince(swappedAt)
            isUp = left > 0
            guard isUp else { return }
            try? await Task.sleep(for: .seconds(left))
            if !Task.isCancelled { isUp = false }
        }
    }
}
