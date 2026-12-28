import SpriteKit

extension IsoWorldScene {
    /// Under a build or demolish tool a finger that rests before it swipes must keep its touch.
    var allowsLongPress: Bool {
        inspectingProvider?() == true
    }

    /// Whether a touch at `y`, in window coordinates, starts where the system's home swipe
    /// does. A window without a bottom inset has no such strip.
    static func startsInHomeSwipeStrip(y: CGFloat, windowHeight: CGFloat, bottomInset: CGFloat) -> Bool {
        y > windowHeight - bottomInset
    }
}

#if os(iOS)
import UIKit

/// iOS-only long-press wiring. Mac has no long-press equivalent: the
/// palette, hover and click flow stays as is. Spec: `rendering-2_5d` /
/// Long-press intent translation.
final class SceneLongPressRecognizer: UILongPressGestureRecognizer {}

extension IsoWorldScene {
    /// Slightly shorter than UIKit's 0.5 s default so the menu feels
    /// immediate. Finger drift beyond `allowableMovement`, the same 10 pt
    /// as `touchSlop`, cancels, which leaves pan and drag-to-paint untouched.
    static let longPressDuration: TimeInterval = 0.4

    func installLongPressRecognizer(on view: SKView) {
        guard !(view.gestureRecognizers ?? []).contains(where: { $0 is SceneLongPressRecognizer }) else { return }
        let recognizer = SceneLongPressRecognizer(target: self, action: #selector(longPressRecognized(_:)))
        recognizer.minimumPressDuration = Self.longPressDuration
        recognizer.delegate = self
        view.addGestureRecognizer(recognizer)
    }

    @objc
    private func longPressRecognized(_ recognizer: UILongPressGestureRecognizer) {
        guard recognizer.state == .began, let view else { return }
        dispatchLongPress(at: convertPoint(fromView: recognizer.location(in: view)))
    }
}

extension IsoWorldScene: UIGestureRecognizerDelegate {
    /// Refused here, not ignored in the callback: a recognised long press cancels the scene's
    /// touches, and the swipe with them.
    public func gestureRecognizerShouldBegin(_: UIGestureRecognizer) -> Bool {
        allowsLongPress
    }

    /// A finger that rests before it swipes home is no long press. Judged by where the touch
    /// started, against the window's inset: the map itself runs under the safe area.
    public func gestureRecognizer(_: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        guard let window = touch.window else { return true }
        return !Self.startsInHomeSwipeStrip(
            y: touch.location(in: window).y,
            windowHeight: window.bounds.height,
            bottomInset: window.safeAreaInsets.bottom
        )
    }
}
#endif
