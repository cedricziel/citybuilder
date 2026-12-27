import Foundation

/// Where in its file a building loop starts, so that workshops of one sound don't play in step.
/// Spec: `audio-playback` / Loops of one sound start apart.
enum LoopPhase {
    /// The phase of the voice in `place`: golden-ratio steps, so any few places stay far apart.
    static func phase(place: Int) -> Double {
        (Double(place) * 0.618_033_988_749_895).truncatingRemainder(dividingBy: 1)
    }

    /// The frame to start at. It follows the clock, so voices keep their distance whenever they start.
    static func startFrame(phase: Double, uptime: TimeInterval, frames: Int64, sampleRate: Double) -> Int64 {
        guard frames > 0 else { return 0 }
        let position = Int64((uptime * sampleRate).rounded()) + Int64((phase * Double(frames)).rounded())
        return position % frames
    }
}
