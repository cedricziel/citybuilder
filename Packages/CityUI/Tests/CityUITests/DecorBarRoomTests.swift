import AppKit
import SwiftUI
import Testing
@testable import CityCore
@testable import CityUI

// Spec: `platform-shells` / Room for Decor in the iPhone's bar.

@MainActor
private final class Frames {
    var buttons: [ThumbBarItem: CGRect] = [:]
}

/// Where the buttons of the bar stand on a screen 375 points wide.
@MainActor
private func buttons(of session: GameSession) -> [ThumbBarItem: CGRect] {
    let layout = HUDLayout.make(size: CGSize(width: 375, height: 667), idiom: .phone)
    let record = Frames()
    let bar = ThumbBarView(session: session, layout: layout)
        .overlayPreferenceValue(ThumbButtonFrames.self) { anchors in
            GeometryReader { proxy in
                let frames = anchors.mapValues { proxy[$0] }
                Color.clear.onChange(of: frames, initial: true) { record.buttons = frames }
            }
        }
        .frame(width: 375 - 2 * layout.margin)
    let host = NSHostingView(rootView: bar)
    host.frame = CGRect(x: 0, y: 0, width: 375, height: 667)
    let window = testWindow(contentRect: host.frame)
    window.contentView = host
    for _ in 0 ..< 3 {
        host.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
    }
    return record.buttons
}

@MainActor
@Test("scenario: seven buttons in german", .closesWindows)
func sevenButtonsInGerman() throws {
    try Language.$scoped.withValue(.de) {
        var world = World.fixtureWithTerrain(width: 24, height: 24, fill: .grass, seed: 1)
        world.economy.balance = 2000
        let session = GameSession(world: world)
        session.showsPhonePanels = true
        let resting = buttons(of: session)
        session.tapThumbBar(.build, at: Date())
        let open = buttons(of: session)

        let words: [(ThumbBarItem, String)] = [
            (.done, "Fertig"), (.category(.town), "Stadt"), (.category(.gather), "Sammeln"),
            (.category(.craft), "Handwerk"), (.category(.decor), "Deko"), (.pause, "Pause"), (.speed, "Tempo")
        ]
        #expect(Set(open.keys) == Set(words.map(\.0)))
        let font = NSFont.systemFont(ofSize: 11, weight: .medium)
        for (item, word) in words {
            let button = try #require(open[item])
            let text = (word as NSString).size(withAttributes: [.font: font, .kern: -0.2]).width
            #expect(button.width >= 40, "\(word) has \(button.width)")
            // The label may shrink a little, down to the 70 % where it would be cut off.
            #expect(button.width >= text * 0.9, "\(word) needs \(text), has \(button.width)")
            #expect(button.height >= 44, "\(word)")
        }
        let pause = try #require(open[.pause])
        let atRest = try #require(resting[.pause])
        #expect(abs(pause.minX - atRest.minX) < 0.01 && abs(pause.width - atRest.width) < 0.01)
        #expect(pause.minY == atRest.minY && pause.height == atRest.height)
    }
}
