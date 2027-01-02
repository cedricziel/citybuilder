#if canImport(AppKit)
import AppKit
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// Spec: `rendering-2_5d` / The coach mark yields to the order board and to a held card (#811, #544).

private let phones = [CalloutPhone.all[0], CalloutPhone.all[3]]

private final class Frames {
    var hint = CGRect.zero
}

/// The HUD with the first-run hint over it, as the root view stacks them.
private struct HintedHUD: View {
    let session: GameSession
    let phone: CalloutPhone

    var body: some View {
        let layout = HUDLayout.make(size: phone.size, idiom: .phone)
        CityRootView(session: session, pauseMenu: nil)
            .hudLayer(
                layout: layout, hudWidth: phone.size.width - layout.margin * 2, worldViewSize: phone.size,
                insets: EdgeInsets(top: phone.top, leading: 0, bottom: phone.bottom, trailing: 0)
            )
            .padding(layout.margin)
            .frame(width: phone.size.width, height: phone.size.height - phone.top - phone.bottom)
            .touchHint(
                session: session, isUnanswered: true,
                inset: CoachmarkLayout.bottomInset(idiom: .phone, controlsHeight: session.hud.bottomControlsHeight)
            ) {}
    }
}

/// Lays the screen out and reads where the hint stands, `.zero` while it gives way.
@MainActor
private func hint(over session: GameSession, on phone: CalloutPhone, shot: String) -> CGRect {
    let record = Frames()
    let view = HintedHUD(session: session, phone: phone)
        .overlayPreferenceValue(CoachmarkParts.self) { anchors in
            GeometryReader { proxy in
                let frame = anchors.values.reduce(CGRect.null) { $0.union(proxy[$1]) }
                let origin = proxy.frame(in: .global).origin
                let global = frame.isNull ? .zero : frame.offsetBy(dx: origin.x, dy: origin.y)
                Color.clear.allowsHitTesting(false).onChange(of: global, initial: true) { record.hint = global }
            }
        }
    let host = NSHostingView(rootView: AnyView(view))
    host.frame = CGRect(origin: .zero, size: phone.size)
    host.additionalSafeAreaInsets = phone.insets
    let window = testWindow(contentRect: host.frame)
    window.contentView = host
    window.setFrameOrigin(NSPoint(x: -5000, y: -5000))
    window.orderBack(nil)
    defer { window.close() }
    for _ in 0 ..< 12 {
        host.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.03))
    }
    keepShot(host, "hint-\(shot)-\(phone.name)-\(Language.current.rawValue)")
    return record.hint
}

@MainActor
private func town(on phone: CalloutPhone) -> GameSession {
    let session = GameSession(world: World.newGame())
    session.tickTimer?.invalidate()
    session.adopt(HUDLayout.make(size: phone.size, idiom: .phone))
    session.hideFirstSteps()
    return session
}

@MainActor
@Test("scenario: the order board hides the coach mark", .closesWindows, arguments: phones, Language.shipped)
private func theOrderBoardHidesTheHint(phone: CalloutPhone, language: Language) {
    Language.$scoped.withValue(language) {
        let session = town(on: phone)
        #expect(hint(over: session, on: phone, shot: "town").height > 0)

        session.toggleOrdersBoard()
        let over = hint(over: session, on: phone, shot: "orders")
        let layout = HUDLayout.make(size: phone.size, idiom: .phone)
        let board = OrderBoardLayout.frame(
            in: phone.size, insets: EdgeInsets(top: phone.top, leading: 0, bottom: phone.bottom, trailing: 0),
            layout: layout, showsMinimap: true, showsFirstSteps: false
        )
        #expect(over == .zero, "hint \(over), board \(String(describing: board))")

        session.toggleOrdersBoard()
        #expect(hint(over: session, on: phone, shot: "closed").height > 0, "it was not answered")
    }
}

@MainActor
@Test("scenario: a held card hides the coach mark", .closesWindows, arguments: phones, Language.shipped)
private func aHeldCardHidesTheHint(phone: CalloutPhone, language: Language) {
    Language.$scoped.withValue(language) {
        let session = town(on: phone)
        session.backupCard = GameSession.backupCard(writtenAt: Date(timeIntervalSince1970: 0), town: "Ravenshore")
        let over = hint(over: session, on: phone, shot: "backup")
        let card = session.hud.messageBanner?.frame ?? .zero
        #expect(card.height > 0)
        #expect(over == .zero, "hint \(over), card \(card)")

        session.dismissHeldCard()
        #expect(hint(over: session, on: phone, shot: "resumed").height > 0, "it was not answered")
    }
}
#endif
