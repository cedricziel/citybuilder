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

    /// Above the build controls on iPhone, so it covers none of them.
    static func bottomInset(idiom: HUDIdiom, controlsHeight: CGFloat) -> CGFloat {
        // As high as a wide banner sits, above the HUD's own margin.
        let margin = HUDLayout(placement: .bottomDock, idiom: idiom).margin
        return idiom == .phone ? SessionBannerLayout.bottomInset(controlsHeight: controlsHeight) + margin : 24
    }
}

extension CoachmarkStore {
    /// An open build tray answers the hint: it is gone for good. True when the tray is open.
    func noteBuildTray(isOpen: Bool) -> Bool {
        if isOpen { dismissTouchPlacementHint() }
        return isOpen
    }

    /// The hint waits for a pending placement and for a held card. On iPhone
    /// portrait a card (the backup or the deficit hint) sits over the hint's
    /// place, so the hint shows only once the card is closed.
    static func touchPlacementHintShows(hintVisible: Bool, session: GameSession) -> Bool {
        hintVisible && session.pendingPlacement == nil && session.heldCard == nil
    }
}
