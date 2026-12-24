import QuartzCore
import SwiftUI

/// Whether the player shows the performance reading, kept in user defaults. Off until switched on.
enum PerformancePreference {
    static let defaultsKey = "Citybuilder.showsPerformance"
}

/// The testing aids, as their own Settings tab: the switch for the performance reading, and the
/// test town where the build offers it.
public struct PerformanceSettingsView: View {
    @AppStorage(PerformancePreference.defaultsKey) private var showsPerformance = false
    @Environment(\.titleScreen) private var titleScreen

    public init() {}

    public var body: some View {
        Form {
            Section {
                Toggle(GameText.string("settings.showPerformance"), isOn: $showsPerformance)
            } footer: {
                Text(GameText.string("settings.showPerformance.note"))
            }
            if let titleScreen, titleScreen.offersTestTown {
                Section {
                    Button(GameText.string("settings.openTestTown")) { titleScreen.openTestTown() }
                } footer: {
                    Text(GameText.string("settings.openTestTown.note"))
                }
            }
        }
    }
}

/// Frame and tick times over the map while the switch is on. It takes no touches, so it never
/// covers a control.
struct PerfOverlayView: View {
    let session: GameSession
    @AppStorage(PerformancePreference.defaultsKey) private var showsPerformance = false

    var body: some View {
        if showsPerformance {
            Reading(session: session)
                .hudChromeTypeSize()
                .allowsHitTesting(false)
        }
    }

    /// Counts frames only while it is on screen.
    private struct Reading: View {
        let session: GameSession
        @State private var meter = FrameMeter()
        @Environment(\.scenePhase) private var scenePhase

        var body: some View {
            // Twice a second is enough to read, and costs next to nothing itself.
            TimelineView(.periodic(from: .now, by: 0.5)) { _ in
                PerfReadingText(lines: meter.times.lines(tickNanos: session.lastTickNanos))
            }
            .onAppear { meter.start() }
            .onDisappear { meter.stop() }
            .onChange(of: scenePhase) { meter.times.restart() }
        }
    }
}

/// The reading's lines on their card. In a narrow column they wrap, so no number is ever cut.
struct PerfReadingText: View {
    let lines: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(lines, id: \.self) { line in
                Text(verbatim: line)
            }
        }
        .font(.caption2.monospacedDigit())
        .fixedSize(horizontal: false, vertical: true)
        .padding(6)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 6))
    }
}

/// Feeds `FrameTimes` from the display's refresh on the main thread, where a slow frame shows as a
/// late call. The Mac has no switch for the reading, so it counts nothing there.
@MainActor
private final class FrameMeter: NSObject {
    var times = FrameTimes()

    #if os(macOS)
    func start() {}
    func stop() {}
    #else
    private var link: CADisplayLink?

    func start() {
        stop()
        times.restart()
        let link = CADisplayLink(target: self, selector: #selector(refreshed))
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    /// The link holds its target, so this also lets the meter go.
    func stop() {
        link?.invalidate()
        link = nil
    }

    @objc private func refreshed(_ link: CADisplayLink) {
        times.note(frameAt: link.timestamp)
    }
    #endif
}
