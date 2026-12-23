import SpriteKit

extension IsoWorldScene {
    /// Under a build or demolish tool a finger that rests before it swipes must keep its touch.
    var allowsLongPress: Bool {
        inspectingProvider?() == true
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
}
#endif
