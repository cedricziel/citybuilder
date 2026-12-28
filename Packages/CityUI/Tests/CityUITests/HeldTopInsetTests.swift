#if canImport(AppKit)
import AppKit
import SwiftUI
import Testing
@testable import CityUI

// Spec: `platform-shells` / A town hides the system status bar.

@Observable
private final class Stage {
    /// The status bar's height, the top safe area around the title.
    var barHeight: CGFloat = 20
    var showsTitle = true
    /// Where the title's top stood last.
    @ObservationIgnored var titleTop: CGFloat?
}

private struct Screen: View {
    let stage: Stage
    @State private var held = HeldTopInset()

    var body: some View {
        ZStack {
            if stage.showsTitle {
                VStack(spacing: 0) {
                    Color.clear.frame(height: 1)
                        .onGeometryChange(for: CGFloat.self, of: { $0.frame(in: .global).minY }, action: { stage.titleTop = $0 })
                    Spacer()
                }
                .holdingTopInset($held)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .safeAreaPadding(.top, stage.barHeight)
    }
}

@MainActor
private final class Title {
    let stage = Stage()
    let host: NSHostingView<Screen>

    init() {
        host = NSHostingView(rootView: Screen(stage: stage))
        resize(to: CGSize(width: 375, height: 667))
    }

    func resize(to size: CGSize) {
        host.frame = CGRect(origin: .zero, size: size)
        settle()
    }

    func settle() {
        for _ in 0 ..< 3 {
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
        }
    }

    func setBar(_ height: CGFloat) {
        stage.barHeight = height
        settle()
    }
}

@MainActor
@Suite("The title's held top inset", .serialized)
struct HeldTopInsetTests {
    @Test("scenario: the title stays put while the status bar goes")
    func staysWhileTheBarGoes() {
        let title = Title()
        #expect(title.stage.titleTop == 20)
        title.setBar(0)
        #expect(title.stage.titleTop == 20)
        title.setBar(20)
        #expect(title.stage.titleTop == 20)
    }

    @Test("scenario: after Quit to Title the title starts where it stood")
    func startsWhereItStood() {
        let title = Title()
        title.stage.showsTitle = false
        title.setBar(0)
        title.stage.titleTop = nil
        title.stage.showsTitle = true
        title.settle()
        #expect(title.stage.titleTop == 20, "the status bar is not back yet")
        title.setBar(20)
        #expect(title.stage.titleTop == 20)
    }

    @Test("a turned device has no inset to hold")
    func turnedDevice() {
        let title = Title()
        title.stage.barHeight = 0
        title.resize(to: CGSize(width: 667, height: 375))
        #expect(title.stage.titleTop == 0)
    }
}
#endif
