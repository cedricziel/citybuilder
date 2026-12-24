import Foundation

/// The time between the frames of the last ten seconds, for the performance reading.
struct FrameTimes {
    static let window: TimeInterval = 10
    static let slow: TimeInterval = 0.034

    private var frames: [(end: TimeInterval, length: TimeInterval)] = []
    private var last: TimeInterval?

    mutating func note(frameAt now: TimeInterval) {
        if let last { frames.append((now, now - last)) }
        last = now
        frames.removeFirst(frames.firstIndex { $0.end >= now - Self.window } ?? frames.count)
    }

    /// Forgets the last frame, so the time the app was away counts as none.
    mutating func restart() {
        last = nil
    }

    var average: TimeInterval? {
        frames.isEmpty ? nil : frames.reduce(0) { $0 + $1.length } / Double(frames.count)
    }

    var worst: TimeInterval? {
        frames.map(\.length).max()
    }

    var slowCount: Int {
        // A frame of just the limit is not over it, whatever the subtraction rounded to.
        frames.count { $0.length > Self.slow + 0.000_01 }
    }

    /// The reading as the overlay shows it, with a dash for what has no value yet.
    func lines(tickNanos: UInt64?) -> [String] {
        func milliseconds(_ value: Double?, digits: Int) -> String {
            value?.formatted(.number.precision(.fractionLength(digits)).locale(Language.current.locale)) ?? "–"
        }
        return [
            GameText.string(
                "perf.frames",
                milliseconds(average.map { $0 * 1000 }, digits: 0),
                milliseconds(worst.map { $0 * 1000 }, digits: 0)
            ),
            GameText.string("perf.slow", slowCount, milliseconds(tickNanos.map { Double($0) / 1_000_000 }, digits: 1))
        ]
    }
}
