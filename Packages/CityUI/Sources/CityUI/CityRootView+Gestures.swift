import CityCore
import SwiftUI

/// Pan / zoom gesture helpers split out of `CityRootView` so the main
/// file stays under SwiftLint's 500-line ceiling.
extension CityRootView {
    #if os(iOS)
    /// Screen points a finger may move and still tap; past them it pans. Matches
    /// `IsoWorldScene.touchSlop`.
    nonisolated static let touchSlop: CGFloat = 10
    #else
    /// The Mac pans from the first point.
    nonisolated static let touchSlop: CGFloat = 0
    #endif

    /// A recognised SwiftUI drag cancels the SpriteKit scene's touches
    /// (UIKit's `cancelsTouchesInView`), so while a build tool is armed
    /// the pan gesture is masked off and drag-to-paint reaches the
    /// scene's `touchesMoved`.
    nonisolated static func panGestureMask(allowsPan: Bool) -> GestureMask {
        allowsPan ? .all : .subviews
    }

    /// Apple TV has neither drag nor pinch; its remote input arrives
    /// separately. On the Mac, pinch, scroll and keys go through
    /// `MacMapInputHost`, which zooms around the cursor.
    ///
    /// simultaneousGesture (vs .gesture) so the underlying SpriteKit scene
    /// still receives touch / mouse events for tap-tile selection. A bare
    /// .gesture(DragGesture(...)) claims the touch sequence and starves the
    /// scene's touchesEnded / mouseUp handlers.
    @ViewBuilder
    func withMapGestures(_ content: some View) -> some View {
        #if os(tvOS)
        tvMapLayer(content)
        #else
        let panned = content
            .reportingDemolish(of: session)
            .simultaneousGesture(panGesture, including: Self.panGestureMask(allowsPan: session.allowsCameraPan))
        #if os(macOS)
        panned
            .background { MacMapInputHost(session: session, stepBack: stepBackState) }
            .focusedSceneValue(\.gameSession, session)
            .focusedSceneValue(\.gameHasSheet, isAnySheetPresented)
        #else
        panned.simultaneousGesture(zoomGesture)
        #endif
        #endif
    }

    #if !os(tvOS)
    /// One-finger drag (iOS) / left-mouse drag (Mac) pans the camera.
    /// Deltas are kept in screen pixels; the GameSession translates to
    /// tile-space via CityRender2D.InputTranslator.
    var panGesture: some Gesture {
        // A recognised drag cancels the scene's touches, so it must not start while a tap is possible.
        DragGesture(minimumDistance: max(Self.touchSlop, 1))
            .onChanged { value in
                // When a build tool is armed, drag is "paint" — handled
                // by the SKScene's mouseDragged / touchesMoved. The pan
                // gesture stays out of the way.
                guard session.allowsCameraPan else { return }
                session.panDrag(to: value.translation, slop: Self.touchSlop)
            }
            .onEnded { _ in
                session.lastPanX = 0
                session.lastPanY = 0
            }
    }

    #endif

    #if os(iOS)
    /// Pinch on iOS. SwiftUI's
    /// MagnificationGesture reports a cumulative scale factor; we apply
    /// the delta since the last reading.
    var zoomGesture: some Gesture {
        MagnificationGesture()
            .onChanged { magnitude in
                let factor = magnitude / session.lastMagnification
                session.handlePinch(factor: factor)
                session.lastMagnification = magnitude
            }
            .onEnded { _ in
                session.lastMagnification = 1.0
            }
    }
    #endif
}

extension GameSession {
    /// Pans by what `translation`, a drag's total so far, adds to the last reading. The first
    /// reading leaves out `slop`, so the map does not jump by the movement that could still tap.
    func panDrag(to translation: CGSize, slop: CGFloat) {
        if lastPanX == 0, lastPanY == 0 {
            let share = min(1, slop / max(hypot(translation.width, translation.height), 1))
            lastPanX = translation.width * share
            lastPanY = translation.height * share
        }
        handlePanDelta(deltaX: translation.width - lastPanX, deltaY: translation.height - lastPanY)
        lastPanX = translation.width
        lastPanY = translation.height
    }
}
