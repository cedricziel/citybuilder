import CoreGraphics
import Foundation

/// A place to keep one-bit flags. `UserDefaults` in the app, a dictionary
/// in tests.
public protocol FlagStoring: AnyObject {
    func flag(forKey key: String) -> Bool
    func setFlag(_ value: Bool, forKey key: String)
}

extension UserDefaults: FlagStoring {
    public func flag(forKey key: String) -> Bool {
        bool(forKey: key)
    }

    public func setFlag(_ value: Bool, forKey key: String) {
        set(value, forKey: key)
    }
}

/// Another store's flags, with nothing written back.
private final class ReadOnlyFlags: FlagStoring {
    private let flags: any FlagStoring

    init(_ flags: any FlagStoring) {
        self.flags = flags
    }

    func flag(forKey key: String) -> Bool {
        flags.flag(forKey: key)
    }

    func setFlag(_: Bool, forKey _: String) {}
}

extension GameSession {
    /// The hints this game reads and marks; a scratch game marks none.
    func coachmarks(keptIn flags: any FlagStoring = UserDefaults.standard) -> CoachmarkStore {
        CoachmarkStore(flags: writable(flags))
    }

    func writable(_ flags: any FlagStoring) -> any FlagStoring {
        isScratch ? ReadOnlyFlags(flags) : flags
    }
}

/// Remembers which first-run hints the player has dismissed. Spec:
/// `rendering-2_5d` / First-run coach mark for touch placement.
public struct CoachmarkStore {
    public static let touchPlacementKey = "com.cedricziel.citybuilder.coachmark.touchPlacement"

    public static let pinchZoomKey = "com.cedricziel.citybuilder.coachmark.pinchZoom"

    private let flags: any FlagStoring

    public init(flags: any FlagStoring = UserDefaults.standard) {
        self.flags = flags
    }

    public var shouldShowTouchPlacementHint: Bool {
        !flags.flag(forKey: Self.touchPlacementKey)
    }

    public func dismissTouchPlacementHint() {
        flags.setFlag(true, forKey: Self.touchPlacementKey)
    }

    public var shouldShowPinchZoomHint: Bool {
        !flags.flag(forKey: Self.pinchZoomKey)
    }

    /// The pinch-to-zoom hint is a banner that expires on its own, so
    /// showing it is what uses it up: call this once it has shown.
    public func markPinchZoomHintShown() {
        flags.setFlag(true, forKey: Self.pinchZoomKey)
    }
}

/// Where the touch placement hint sits. Spec: `rendering-2_5d` / First-run coach mark for touch placement.
enum CoachmarkLayout {
    /// The iPhone has a Build button to name. Elsewhere the way in is the long press.
    static func hintKey(idiom: HUDIdiom) -> String {
        idiom == .phone ? "touch.buildHint" : "touch.longPressHint"
    }

    /// Whether the hint shows: until it is answered, unless its place is taken. On iPhone a
    /// building's card stands there, so the hint waits for the card to close. Spec:
    /// `rendering-2_5d` / The coach mark yields to a building's card.
    static func showsHint(
        isUnanswered: Bool, isHidden: Bool, isPhone: Bool, isCardOpen: @autoclosure () -> Bool
    ) -> Bool {
        isUnanswered && !isHidden && !(isPhone && isCardOpen())
    }

    /// Above the build controls, so it covers none of them: as high as a wide
    /// banner sits, above the HUD's own margin.
    static func bottomInset(idiom: HUDIdiom, controlsHeight: CGFloat) -> CGFloat {
        SessionBannerLayout.bottomInset(controlsHeight: controlsHeight) + HUDLayout(placement: .bottomDock, idiom: idiom).margin
    }
}

extension CoachmarkStore {
    /// An open build tray answers the hint: it is gone for good. True when the tray is open.
    func noteBuildTray(isOpen: Bool) -> Bool {
        if isOpen { dismissTouchPlacementHint() }
        return isOpen
    }
}
