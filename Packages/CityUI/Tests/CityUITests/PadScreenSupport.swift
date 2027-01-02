#if canImport(AppKit)
import AppKit
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

/// An iPad screen or window, with its safe area.
struct PadScreen: CustomTestStringConvertible, Sendable {
    let name: String
    let size: CGSize
    var top: CGFloat = 24
    var bottom: CGFloat = 20

    var testDescription: String {
        name
    }

    var layout: HUDLayout {
        HUDLayout.make(size: size, idiom: .pad)
    }

    static let portrait = PadScreen(name: "portrait", size: CGSize(width: 834, height: 1210))
    static let landscape = PadScreen(name: "landscape", size: CGSize(width: 1210, height: 834))
    static let half = PadScreen(name: "507 pt", size: CGSize(width: 507, height: 1210))
    static let narrow = PadScreen(name: "320 pt", size: CGSize(width: 320, height: 1210))
    static let all = [portrait, landscape, half, narrow]
}

/// Where the pieces of an iPad's screen were laid out.
final class PadFrames {
    var card = CGRect.zero
    var guide = CGRect.zero
}

/// The selection's card under the HUD on `screen`, as the root view stacks them.
@MainActor
func showPad(_ session: GameSession, on screen: PadScreen, isExpanded: Bool = false) -> (PadFrames, NSWindow) {
    let record = PadFrames()
    let layout = screen.layout
    let root = CityRootView(session: session, pauseMenu: nil, settings: { EmptyView() })
    let insets = EdgeInsets(top: screen.top, leading: 0, bottom: screen.bottom, trailing: 0)
    let view = ZStack(alignment: .top) {
        if session.isBuildingCardOpen {
            InspectorCalloutView(
                session: session, viewModel: session.inspector, tile: session.cardTile ?? TileCoordinate(x: 0, y: 0),
                layout: session.hudLayout(layout, showsBoard: false), showsMinimap: root.showsCornerMinimap,
                isExpanded: .constant(isExpanded)
            )
        }
        root.hudLayer(layout: layout, hudWidth: screen.size.width - layout.margin * 2, worldViewSize: screen.size, insets: insets)
            .padding(layout.margin)
    }
    .overlayPreferenceValue(CalloutCardFrame.self) { anchor in
        GeometryReader { proxy in
            let frame = anchor.map { proxy.frame(in: .global).origin.applied(to: proxy[$0]) } ?? .zero
            Color.clear.allowsHitTesting(false).onChange(of: frame, initial: true) { record.card = frame }
        }
    }
    .overlayPreferenceValue(GuideCardBounds.self) { anchor in
        GeometryReader { proxy in
            let frame = anchor.map { proxy.frame(in: .global).origin.applied(to: proxy[$0]) } ?? .zero
            Color.clear.allowsHitTesting(false).onChange(of: frame, initial: true) { record.guide = frame }
        }
    }
    .scrollIndicators(.never)
    .frame(width: screen.size.width, height: screen.size.height - screen.top - screen.bottom)
    let host = NSHostingView(rootView: AnyView(view))
    host.frame = CGRect(origin: .zero, size: screen.size)
    host.additionalSafeAreaInsets = NSEdgeInsets(top: screen.top, left: 0, bottom: screen.bottom, right: 0)
    let window = testWindow(contentRect: host.frame)
    window.contentView = host
    window.setFrameOrigin(NSPoint(x: -5000, y: -5000))
    window.orderBack(nil)
    settlePad(record, window, session)
    return (record, window)
}

/// Lays the screen out until its pieces stop moving.
@MainActor
func settlePad(_ record: PadFrames, _ window: NSWindow, _ session: GameSession) {
    guard let host = window.contentView else { return }
    var before: [CGRect] = []
    for turn in 0 ..< 60 {
        host.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.03))
        let now = [record.card, record.guide, session.hud.messageBanner?.frame ?? .zero]
        if turn > 6, now == before { break }
        before = now
    }
}

private extension CGPoint {
    func applied(to rect: CGRect) -> CGRect {
        rect.offsetBy(dx: x, dy: y)
    }
}
#endif
