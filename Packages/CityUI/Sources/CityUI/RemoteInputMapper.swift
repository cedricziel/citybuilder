import CityCore
import Foundation

/// Which part of the screen owns the remote. Spec: `tv-remote-controls`
/// / One input owner per mode.
public enum RemoteFocus: Hashable, Sendable {
    case map, hud
}

/// One normalised event from the Siri Remote or a game controller.
/// Design D4.
public enum RemoteInput: Hashable, Sendable {
    /// Screen points the reticle should travel across the map.
    case swipe(dx: Double, dy: Double)
    case click(RemoteDirection)
    case selectDown, selectUp
    /// The system took the press away, so nothing was held.
    case selectCancelled
    case playPauseDown, playPauseUp
    case back
    /// A controller's Menu button.
    case menu
    /// A controller's X button: opens the map overview.
    case overview
    /// Trigger zoom, -1 (out) to 1 (in), sent once per controller update.
    case zoomAxis(Double)
    case focusChanged(RemoteFocus)
    /// The host's frame clock; lets holds fire while a button is down.
    case tick
}

/// What the view layer does in response to an input.
public enum RemoteEffect: Equatable, Sendable {
    case focusHUD, focusMap
    /// Focus moves into the selected building's inspector callout.
    case focusInspector
}

/// Turns remote and controller input into `GameSession` calls and focus
/// changes. Platform-neutral, with time passed in, so the macOS test run
/// covers every rule. Design D4.
@MainActor
public struct RemoteInputMapper {
    /// A press held this long is a hold rather than a click.
    public static let holdDuration: TimeInterval = 0.4
    /// A select held this long takes the last placement back. Longer than
    /// `holdDuration`, so that a slow click removes nothing.
    public static let undoHoldDuration: TimeInterval = 1
    /// Zoom factor per controller update at full trigger.
    static let triggerZoomRate = 0.03

    public internal(set) var focus: RemoteFocus = .map
    private var playPauseDownAt: TimeInterval?
    var selectDownAt: TimeInterval?
    var selectHoldFired = false
    /// The step the held select would take back: the one on offer when it
    /// went down.
    var undoHoldStep: UInt32?
    /// A select went down while the overview was open.
    var overviewSelectArmed = false
    var tooltip = HoverTooltipController()

    public init() {}

    public mutating func handle(_ input: RemoteInput, at time: TimeInterval, session: GameSession) -> [RemoteEffect] {
        defer { updateTooltip(at: time, session: session) }
        if input == .selectCancelled {
            releaseSelect()
            overviewSelectArmed = false
            return []
        }
        if let effects = handleOverview(input, session: session) {
            return effects
        }
        return handleOnMap(input, at: time, session: session)
    }

    private mutating func handleOnMap(_ input: RemoteInput, at time: TimeInterval, session: GameSession) -> [RemoteEffect] {
        switch input {
        case let .focusChanged(newFocus):
            focus = newFocus
            releaseSelect()
        case .playPauseDown:
            playPauseDownAt = time
        case .playPauseUp:
            return playPauseReleased(at: time, session: session)
        case .tick:
            holdPlayPauseIfDue(at: time, session: session)
            holdSelectIfDue(at: time, session: session)
        case .selectDown where focus == .map:
            selectDownAt = time
            selectHoldFired = false
            undoHoldStep = session.undoHoldOffer.flatMap { $0.isWaiting ? nil : $0.step }
        case .selectUp where focus == .map:
            return selectReleased(at: time, session: session)
        case let .swipe(dx, dy) where focus == .map:
            session.handlePanDelta(deltaX: -dx, deltaY: -dy)
            stretchRow(session: session)
        case let .click(direction) where focus == .map:
            let previous = session.reticleTile
            session.stepCamera(direction)
            paintAfterClick(from: previous, session: session)
        case .back:
            return back(session: session)
        case .menu:
            session.pauseByPlayer()
        case let .zoomAxis(value) where focus == .map:
            session.updateCamera { $0.multiplyZoom(by: 1 + Self.triggerZoomRate * value) }
        default:
            break
        }
        return []
    }

    private mutating func holdPlayPauseIfDue(at time: TimeInterval, session: GameSession) {
        guard let downAt = playPauseDownAt, time - downAt >= Self.holdDuration else { return }
        playPauseDownAt = nil
        if focus == .map {
            session.cycleZoomLevel()
        }
    }

    /// A short press moves focus between the map and the HUD. Design D7.
    private mutating func playPauseReleased(at time: TimeInterval, session: GameSession) -> [RemoteEffect] {
        holdPlayPauseIfDue(at: time, session: session)
        guard playPauseDownAt != nil else { return [] }
        playPauseDownAt = nil
        // A short press does nothing while the overview is open; the rest
        // of its input is `handleOverview`'s.
        if session.overview != nil, focus == .map { return [] }
        switch focus {
        case .map:
            focus = .hud
            releaseSelect()
            return [.focusHUD]
        case .hud:
            focus = .map
            return [.focusMap]
        }
    }
}
