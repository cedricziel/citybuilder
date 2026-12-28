import CoreGraphics
import Foundation

/// The screen directions a bird is drawn in, counter-clockwise from east.
enum BirdHeading: String, CaseIterable {
    case east = "e", northEast = "ne", north = "n", northWest = "nw"
    case west = "w", southWest = "sw", south = "s", southEast = "se"

    /// The drawn direction nearest `velocity`, with y up as in the scene.
    init(velocity: CGVector) {
        let turn = Int((atan2(velocity.dy, velocity.dx) / (.pi / 4)).rounded())
        self = Self.allCases[(turn + 8) % 8]
    }
}

/// A rook flaps quickly in short runs; a gull beats slowly and hangs longer on the wind.
enum BirdKind: String, CaseIterable {
    case rook, gull

    /// The wide mid-beat: wings level, which a bird also glides on.
    static let glideFrame = 1
    private static let frameCount = 4

    private var secondsPerFrame: Double {
        self == .rook ? 0.1 : 0.14
    }

    private var beats: Int {
        self == .rook ? 3 : 2
    }

    /// Seconds with the wings held level after a run of beats.
    var glide: Double {
        self == .rook ? 0.9 : 1.8
    }

    /// A run of beats and the glide after it.
    var cycle: Double {
        Double(beats * Self.frameCount) * secondsPerFrame + glide
    }

    func frame(at time: Double) -> Int {
        let within = time.truncatingRemainder(dividingBy: cycle)
        guard within < cycle - glide else { return Self.glideFrame }
        return Int(within / secondsPerFrame) % Self.frameCount
    }

    func textureName(heading: BirdHeading, frame: Int) -> String {
        "bird-\(rawValue)-\(heading.rawValue)-\(frame)"
    }
}
