import AVFoundation
import CityCore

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

    /// What a loop with `channels` is turned by to sit level with a mono one, which the mixer
    /// spreads over both sides at 3 dB down.
    static func trim(channels: AVAudioChannelCount) -> Float {
        channels == 2 ? Float(0.5.squareRoot()) : 1
    }

    /// Which side a stereo loop at `tile` leans to for a listener at `listener`: its side of the
    /// screen, where the isometric map draws a tile by column minus row. It stops short of one side
    /// alone, so the loop stays wide, and fades out near the listener.
    static func pan(from listener: TileCoordinate, to tile: TileCoordinate) -> Float {
        let right = Double((tile.x - listener.x) - (tile.y - listener.y)) / 2.0.squareRoot()
        let reach = max(Double(AudioEngine.defaultReferenceDistance), LoopSelection.distance(listener, tile))
        return Float(0.6 * right / reach)
    }

    /// How much of a loop `tiles` away arrives, as the environment node's inverse distance model
    /// attenuates it.
    static func arrival(tiles: Double, reference: Double, max maximum: Double, rolloff: Double) -> Double {
        let beyond = max(0, min(tiles, maximum) - reference)
        return reference / (reference + rolloff * beyond)
    }
}
