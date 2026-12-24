import CoreGraphics
import Foundation

/// Where the build controls sit. Spec: `platform-shells` / Adaptive HUD
/// per idiom.
public enum HUDDock: Equatable, Sendable {
    case leftRail
    case bottomDock

    public static func placement(for size: CGSize) -> HUDDock {
        size.width > size.height ? .leftRail : .bottomDock
    }
}

/// The device family the HUD lays out for. Passed in rather than read
/// from the screen size, so a large Mac window never gets the TV layout.
public enum HUDIdiom: Equatable, Sendable {
    case phone
    case pad
    case mac
    case tv

    public var isTouch: Bool {
        self == .phone || self == .pad
    }
}

/// The HUD's idiom rules in one value. Spec: `platform-shells` / Adaptive
/// HUD per idiom.
public struct HUDLayout: Equatable, Sendable {
    public let placement: HUDDock
    public let idiom: HUDIdiom
    /// Narrower than 600 points, such as an iPad app in Slide Over: the
    /// minimap takes the phone's size.
    public var isCompactWidth = false
    /// Shorter than 500 points, such as an iPhone in landscape.
    public var isCompactHeight = false
    /// The order board is open, so the first-steps card shows as its capsule.
    public var forcesFirstStepsCollapsed = false
    /// An iPad window as narrow as a phone, which takes the phone's layout (`idiom`).
    public var isNarrowPad = false

    /// Below this width an iPad window has no room for the iPad's HUD.
    static let narrowPadWidth: CGFloat = 500

    public static func make(size: CGSize, idiom: HUDIdiom) -> HUDLayout {
        // A view not laid out yet has no width, and is not narrow.
        let isNarrowPad = idiom == .pad && size.width > 0 && size.width < narrowPadWidth
        return HUDLayout(
            placement: HUDDock.placement(for: size), idiom: isNarrowPad ? .phone : idiom,
            isCompactWidth: size.width < 600, isCompactHeight: size.height < 500, isNarrowPad: isNarrowPad
        )
    }

    /// How far the HUD of a narrow iPad window moves down to clear the window's controls, which the
    /// system reports as the top-leading corner's inset. A full-screen window has none.
    func windowControlsClearance(_ controls: CGSize) -> CGFloat {
        isNarrowPad ? max(0, controls.height - margin) : 0
    }

    /// The first-hour guide shows as its one-line capsule. Spec:
    /// `platform-shells` / First-hour guide.
    public var collapsesFirstSteps: Bool {
        isCompactWidth || isCompactHeight || forcesFirstStepsCollapsed
    }

    /// The same layout with the first-steps card collapsed.
    public var withFirstStepsCollapsed: HUDLayout {
        var layout = self
        layout.forcesFirstStepsCollapsed = true
        return layout
    }

    public var isPhone: Bool {
        idiom == .phone
    }

    /// Hotkey letters only make sense with a keyboard.
    public var showsHotkeys: Bool {
        idiom == .mac
    }

    /// The orders entry is a round button with the offer dot where the top
    /// bar has no room for its word: on a phone, and on Apple TV (#305).
    public var showsRoundOrdersEntry: Bool {
        isPhone || idiom == .tv
    }

    public var foldsMenus: Bool {
        isPhone && placement == .bottomDock
    }

    /// Apple TV's safe area already insets the screen edges.
    public var margin: CGFloat {
        switch idiom {
        case .phone: 8
        case .tv: 0
        case .pad, .mac: 16
        }
    }

    public var railWidth: CGFloat {
        isPhone ? 56 : 76
    }

    /// The room the rail and its gap take on the left, zero with the dock.
    public var railInset: CGFloat {
        placement == .leftRail ? railWidth + 8 : 0
    }

    /// Raises a control's height to `controlHeight` on Apple TV, so every
    /// focusable control has room for its focus highlight.
    public func focusableHeight(_ height: CGFloat) -> CGFloat {
        idiom == .tv ? max(height, controlHeight) : height
    }

    /// On Apple TV the extra height leaves room for the focus highlight.
    public var controlHeight: CGFloat {
        switch idiom {
        case .phone: 44
        case .pad: 50
        case .mac: 40
        case .tv: 66
        }
    }

    public var drawerColumns: Int {
        isPhone || placement == .bottomDock ? 4 : 3
    }
}
