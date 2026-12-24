import SwiftUI

/// The controls iPadOS draws in the top-leading corner of a window that does not fill the screen.
/// Spec: `platform-shells` / An iPad window's controls stay clear.
extension HUDLayout {
    /// How far an iPad's HUD moves down to clear the window's controls, which the system reports as
    /// the top-leading corner's inset. A full-screen window has none.
    func windowControlsClearance(_ controls: CGSize) -> CGFloat {
        idiom == .pad || isNarrowPad ? max(0, controls.height - margin) : 0
    }

    /// The safe area the HUD lays out in, whose top is below the window's controls. Every frame
    /// that keeps clear of the top bar counts from it.
    func hudInsets(safeArea: EdgeInsets, windowControls: CGSize) -> EdgeInsets {
        var insets = safeArea
        insets.top += windowControlsClearance(windowControls)
        return insets
    }
}

extension GeometryProxy {
    func hudInsets(for layout: HUDLayout) -> EdgeInsets {
        layout.hudInsets(safeArea: safeAreaInsets, windowControls: windowControlsSize)
    }

    /// What an iPad window's controls take of this view's top-leading corner; zero without them.
    private var windowControlsSize: CGSize {
        #if os(iOS)
        if #available(iOS 26.0, *) { return containerCornerInsets.topLeading }
        #endif
        return .zero
    }
}
