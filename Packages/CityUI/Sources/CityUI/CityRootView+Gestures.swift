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
            .modifier(MapPan(session: session))
        #if os(macOS)
        panned
            .background {
                MacMapInputHost(session: session, stepBack: stepBackState) { showsMinimap.toggle() }
            }
            .focusedSceneValue(\.gameSession, session.isUnderTitle ? nil : session)
            .focusedSceneValue(\.gameHasSheet, isAnySheetPresented)
        #else
        panned.modifier(PinchZoom(session: session))
        #endif
        #endif
    }
}

#if !os(tvOS)
/// One-finger drag (iOS) / left-mouse drag (Mac): it pans the camera, or on
/// the iPhone carries the pending building it started on.
private struct MapPan: ViewModifier {
    let session: GameSession
    /// SwiftUI resets it when the drag ends and when it is cancelled.
    @GestureState private var isDragging = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .simultaneousGesture(drag, including: CityRootView.panGestureMask(allowsPan: session.allowsCameraPan))
            .onChange(of: isDragging) { _, isDragging in
                if !isDragging { session.endDrag(animated: !reduceMotion) }
            }
    }

    private var drag: some Gesture {
        // A recognised drag cancels the scene's touches, so it must not start while a tap is possible.
        // The map fills the screen, so screen points are its points.
        DragGesture(minimumDistance: max(CityRootView.touchSlop, 1), coordinateSpace: .global)
            .updating($isDragging) { _, isDragging, _ in isDragging = true }
            .onChanged { value in
                // When a build tool is armed, drag is "paint" — handled
                // by the SKScene's mouseDragged / touchesMoved. The pan
                // gesture stays out of the way.
                guard session.allowsCameraPan else { return }
                session.mapDrag(from: value.startLocation, to: value.location, slop: CityRootView.touchSlop)
            }
    }
}
#endif

#if os(iOS)
/// Pinch on iOS, around the point where it started.
private struct PinchZoom: ViewModifier {
    let session: GameSession
    /// SwiftUI resets it when the pinch ends and when it is cancelled.
    @GestureState private var isPinching = false

    func body(content: Content) -> some View {
        // The reader fills the screen, as the map does, so the gesture's points are the map's.
        GeometryReader { proxy in
            content.simultaneousGesture(
                MagnifyGesture()
                    .updating($isPinching) { _, isPinching, _ in isPinching = true }
                    .onChanged { value in
                        session.pinch(to: value.magnification, from: value.startLocation, in: proxy.size)
                    }
            )
        }
        .ignoresSafeArea()
        .onChange(of: isPinching) { _, isPinching in
            if !isPinching { session.lastMagnification = 1 }
        }
    }
}
#endif

extension GameSession {
    /// Pans by what `translation`, a drag's total so far, adds to the last reading. The first
    /// reading leaves out `slop`, so the map does not jump by the movement that could still tap.
    func panDrag(to translation: CGSize, slop: CGFloat) {
        if lastPanX == 0, lastPanY == 0 {
            let share = min(1, slop / max(hypot(translation.width, translation.height), 1))
            lastPanX = translation.width * share
            lastPanY = translation.height * share
        }
        // A pinch holds its point still: the drag one of its fingers makes only keeps its place.
        if lastMagnification == 1 {
            handlePanDelta(deltaX: translation.width - lastPanX, deltaY: translation.height - lastPanY)
        }
        lastPanX = translation.width
        lastPanY = translation.height
    }

    /// Zooms by what `magnification`, a pinch's total so far, adds to the last reading, keeping
    /// the map point at `start` in place. `start` is in a view of `size` centred on the map's.
    func pinch(to magnification: CGFloat, from start: CGPoint, in size: CGSize) {
        dropCarriedBuilding()
        let offset = CGSize(width: start.x - size.width / 2, height: start.y - size.height / 2)
        zoom(by: magnification / lastMagnification, aroundScreenOffset: offset)
        lastMagnification = magnification
    }
}
