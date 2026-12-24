import Foundation

/// How far building loops are turned down so that many at once stay under the music. Their power
/// adds, so eight beside the listener would come out 9 dB above one. Each plays at the cube root of
/// how many arrive, and eight come out 3 dB above one.
/// Spec: `audio-playback` / A busy town stays under the music.
enum LoopMix {
    /// The share of its own volume each loop plays at. `arrivals` is how much of each playing loop
    /// reaches the listener; one that barely arrives barely counts.
    static func gain(arrivals: [Double]) -> Float {
        let loops = arrivals.reduce(0) { $0 + $1 * $1 }
        return Float(pow(max(1, loops), -1.0 / 3))
    }

    /// How much of a loop `tiles` away arrives, as the environment node's inverse distance model
    /// attenuates it.
    static func arrival(tiles: Double, reference: Double, max maximum: Double, rolloff: Double) -> Double {
        let beyond = max(0, min(tiles, maximum) - reference)
        return reference / (reference + rolloff * beyond)
    }
}
