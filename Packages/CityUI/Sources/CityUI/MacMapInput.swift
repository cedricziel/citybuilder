import CoreGraphics
import Foundation

/// A camera move from the Mac's pointer or keyboard. `pan` is in screen
/// points, y down, as a drag would move the map; `zoom` is a factor.
public enum MapCameraAction: Equatable, Sendable {
    case pan(CGSize)
    case zoom(Double)
}

/// Turns Mac trackpad, mouse and key input into camera actions. Pure, so
/// it is testable without `NSEvent`. Spec: `platform-shells` / Mac
/// trackpad and mouse camera, Mac keyboard camera.
public enum MacMapInput {
    /// A tile's width in screen points at zoom 1.
    static let tileWidth: Double = 64
    /// Zoom per mouse-wheel notch.
    static let wheelZoomStep = 1.1

    /// Precise deltas (a trackpad, or a Magic Mouse's touch surface) pan as
    /// a drag would; they already follow the system scroll direction.
    /// AppKit names no scroll device, so precision is the policy: a
    /// line-based wheel zooms, in when it turns away from the player
    /// whatever that setting.
    public static func scroll(deltaX: CGFloat, deltaY: CGFloat, isPrecise: Bool, isInverted: Bool) -> MapCameraAction {
        if isPrecise {
            return .pan(CGSize(width: deltaX, height: deltaY))
        }
        let notches = Double(isInverted ? -deltaY : deltaY)
        return .zoom(pow(wheelZoomStep, notches))
    }

    /// A right- or middle-drag pans like a left-drag.
    public static func drag(deltaX: CGFloat, deltaY: CGFloat) -> MapCameraAction {
        .pan(CGSize(width: deltaX, height: deltaY))
    }

    /// The arrow keys and WASD pan toward the side they name; `+`, `=`
    /// and `-` zoom. A pan key moves one tile width of the map whatever
    /// the zoom. `characters` is the key's `charactersIgnoringModifiers`;
    /// U+F700 to U+F703 are AppKit's arrow keys.
    public static func key(_ characters: String, atZoom zoom: Double = 1) -> MapCameraAction? {
        let panStep = CGFloat(tileWidth * zoom)
        return switch characters.lowercased() {
        case "a", "\u{F702}": .pan(CGSize(width: panStep, height: 0))
        case "d", "\u{F703}": .pan(CGSize(width: -panStep, height: 0))
        case "w", "\u{F700}": .pan(CGSize(width: 0, height: panStep))
        case "s", "\u{F701}": .pan(CGSize(width: 0, height: -panStep))
        case "+", "=": .zoom(GameSession.zoomStep)
        case "-": .zoom(1 / GameSession.zoomStep)
        default: nil
        }
    }
}

extension MacMapInput {
    /// Return and Enter build what the gap view shows, wherever the keyboard focus is.
    @MainActor
    static func confirms(_ characters: String, in session: GameSession) -> Bool {
        session.pendingRoadGap != nil && (characters == "\r" || characters == "\u{3}")
    }
}

/// A bare key that stands for a button of the HUD.
enum MacHUDKey: Equatable {
    case rail(ThumbBarItem)
    case minimap
}

extension MacMapInput {
    /// The build rail's keys and the minimap's. The monitor takes them, since a button's own
    /// shortcut gets nothing while the map's view has the focus.
    @MainActor
    static func hudKey(_ characters: String) -> MacHUDKey? {
        let key = characters.lowercased()
        if key == String(MinimapLayout.hotkey) { return .minimap }
        return GameSession.buildKeys.first { String($0.key) == key }.map { .rail($0.item) }
    }
}

public extension MacMapInput {
    /// ⌘= zooms in, as ⌘+ does from the Game menu: on many layouts `+`
    /// needs Shift.
    static func commandKey(_ characters: String) -> MapCameraAction? {
        characters == "=" ? .zoom(GameSession.zoomStep) : nil
    }
}

public extension GameSession {
    /// Zooms by `factor`, within the camera's limits, keeping the map point
    /// under `offset` (screen points from the view's center, y down) in
    /// place.
    func zoom(by factor: Double, aroundScreenOffset offset: CGSize) {
        let before = world.camera.zoom
        updateCamera { $0.multiplyZoom(by: factor) }
        let keep = 1 - world.camera.zoom / before
        guard keep != 0 else { return }
        handlePanDelta(deltaX: offset.width * keep, deltaY: offset.height * keep)
    }

    func apply(_ action: MapCameraAction, aroundScreenOffset offset: CGSize = .zero) {
        switch action {
        case let .pan(delta): handlePanDelta(deltaX: delta.width, deltaY: delta.height)
        case let .zoom(factor): zoom(by: factor, aroundScreenOffset: offset)
        }
    }
}
