import CityCore
import SwiftUI

/// The iPhone swaps its build controls for the placement bar while a
/// building waits for confirmation. Every other idiom keeps its controls.
/// Spec: `platform-shells` / Placement bar on iPhone.
extension CityRootView {
    func showsPlacementBar(layout: HUDLayout) -> Bool {
        layout.isPhone && session.pendingPlacement != nil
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
                PlacementBarHost(session: session)
                    .frame(maxWidth: layout.placement == .leftRail ? PlacementBarLayout.landscapeWidth : .infinity)
                    .measuringBottomControls()
            }
        }
    }
}

/// The bar fed from the session, saying each refusal aloud.
private struct PlacementBarHost: View {
    let session: GameSession

    var body: some View {
        if let content = session.placementBar {
            PlacementBarView(content: content) {
                session.confirmFromPlacementBar()
                // A refused check leaves the bar as it was, so VoiceOver hears the reason again.
                if let reason = session.placementBar?.reason { announce(reason) }
            } cancel: {
                session.cancelFromPlacementBar()
            }
            .equatable()
            .onGeometryChange(for: CGFloat.self, of: \.size.height) { session.hud.placementBarHeight = $0 }
            .onChange(of: content.reason, initial: true) { _, reason in
                if let reason { announce(reason) }
            }
        }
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
            if layout.isPhone { BarSwapShield(hud: hud, controlsHeight: controlsHeight) }
        }
        .panelAnimation(value: isShowing)
    }
}

/// Swallows taps along the bottom edge for a moment after the bars swap.
private struct BarSwapShield: View {
    let hud: HUDViewModel
    let controlsHeight: CGFloat
    @State private var isUp = false

    var body: some View {
        VStack {
            Spacer(minLength: 0)
            if isUp {
                Color.clear
                    .frame(height: max(hud.placementBarHeight, controlsHeight))
                    .contentShape(Rectangle())
                    .onTapGesture {}
                    .accessibilityHidden(true)
            }
        }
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
