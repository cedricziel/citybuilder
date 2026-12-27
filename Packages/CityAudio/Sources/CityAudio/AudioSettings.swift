import Foundation

/// Persisted audio settings: per-bus volumes and master mute. Backed by
/// `UserDefaults` so values survive app launches. Per spec `audio-playback`
/// "Per-bus volume control" and "Volume settings persist".
///
/// In Phase 1 (M11), the app shell wires these values into `AudioEngine`
/// at construction time and observes changes from the Settings UI. M13
/// adds iCloud key-value sync on top of the same three keys.
public final class AudioSettings: @unchecked Sendable {
    private let defaults: UserDefaults
    /// Called after a volume or mute is set, so the running mix follows at once.
    var onMixChange: (() -> Void)?

    /// Storage keys — kept here so `icloud-sync` can use the same names
    /// when wiring the CloudKit KV-store mirror.
    public enum Key {
        public static let musicVolume = "audio.musicVolume"
        public static let sfxVolume = "audio.sfxVolume"
        public static let muted = "audio.muted"
        public static let spatialEnabled = "audio.spatialEnabled"
        public static let musicDucksUnderSFX = "audio.musicDucksUnderSFX"
    }

    /// Default volumes if no prior value is stored. Music sits slightly
    /// under SFX so click feedback always cuts through the bed.
    public static let defaultMusicVolume: Float = 0.6
    public static let defaultSFXVolume: Float = 0.8
    /// Default for the spatial-audio toggle. Spec D4 — on by default;
    /// players opt out for accessibility / mono output.
    public static let defaultSpatialAudioEnabled: Bool = true
    /// Default for the music-ducks-under-SFX toggle. Spec
    /// `enrich-audio-world` D3 — on by default.
    public static let defaultMusicDucksUnderSFX: Bool = true

    public init(userDefaults: UserDefaults = .standard) {
        self.defaults = userDefaults
    }

    public var musicVolume: Float {
        get {
            guard defaults.object(forKey: Key.musicVolume) != nil else {
                return Self.defaultMusicVolume
            }
            return defaults.float(forKey: Key.musicVolume)
        }
        set {
            defaults.set(newValue, forKey: Key.musicVolume)
            onMixChange?()
        }
    }

    public var sfxVolume: Float {
        get {
            guard defaults.object(forKey: Key.sfxVolume) != nil else {
                return Self.defaultSFXVolume
            }
            return defaults.float(forKey: Key.sfxVolume)
        }
        set {
            defaults.set(newValue, forKey: Key.sfxVolume)
            onMixChange?()
        }
    }

    public var isMuted: Bool {
        get { defaults.bool(forKey: Key.muted) }
        set {
            defaults.set(newValue, forKey: Key.muted)
            onMixChange?()
        }
    }

    /// Spatial audio toggle. When false, every loop plays in the middle.
    /// Defaults to true.
    public var spatialAudioEnabled: Bool {
        get {
            guard defaults.object(forKey: Key.spatialEnabled) != nil else {
                return Self.defaultSpatialAudioEnabled
            }
            return defaults.bool(forKey: Key.spatialEnabled)
        }
        set { defaults.set(newValue, forKey: Key.spatialEnabled) }
    }

    /// When true, the engine wraps the cue dispatcher in `MusicDucker` so
    /// SFX cues briefly dip the music bus. Defaults to true.
    public var musicDucksUnderSFX: Bool {
        get {
            guard defaults.object(forKey: Key.musicDucksUnderSFX) != nil else {
                return Self.defaultMusicDucksUnderSFX
            }
            return defaults.bool(forKey: Key.musicDucksUnderSFX)
        }
        set { defaults.set(newValue, forKey: Key.musicDucksUnderSFX) }
    }
}
