import CityCore
import Foundation

/// Hand-authored routing table that maps `WorldEvent` case names to one
/// or more audio cues. Loaded from `Resources/Audio/bindings.json` at
/// engine startup. Per spec `audio-playback` "Bindings file maps events
/// to cues".
public struct Bindings: Codable, Sendable, Equatable {
    public let version: Int
    /// Keys are `WorldEvent` case names (e.g. `"buildingPlaced"`). Values
    /// are arrays of cues — `AudioCoordinator` picks one per dispatch
    /// when more than one is bound.
    public let bindings: [String: [Cue]]
    public let music: MusicSection?
    /// Optional ambient bed: a track that plays as a loop on the
    /// `ambient` bus while any building exists. See spec
    /// `audio-playback` — Ambient bed section.
    public let ambient: AmbientSection?
    /// The least seconds between two one-shots of an event, for events that need more than the
    /// limiter's own gap.
    public let oneShotGaps: [String: Double]?
    /// At most this many buildings sound the same loop at once; nil for no limit of its own.
    public let loopsPerSound: Int?
    /// The events whose sounds lower the music; nil lowers it for every `sfx` cue.
    public let duckingEvents: [String]?

    /// Whether a cue starts playback or stops the active loop for the
    /// event's primary entity. Default `.start` matches Phase 1 semantics.
    public enum CueAction: String, Codable, Sendable, Equatable {
        case start
        case stop
    }

    public struct Cue: Codable, Sendable, Equatable {
        /// Path relative to `Resources/Audio/`. Required for `.start` cues;
        /// ignored for `.stop` cues (the empty string is the conventional
        /// placeholder so authors can omit it in JSON).
        public let file: String
        public let bus: AudioBus
        public let volume: Float?
        public let loop: Bool?
        /// Opt in / out of spatial routing for this cue. nil → defaults to
        /// spatialized iff `bus == .loop` (see `DispatchedCue.isSpatialized`).
        public let spatialize: Bool?
        /// `.start` (default) → dispatch playback; `.stop` → look up the
        /// event's primary entity and halt its active loop.
        public let action: CueAction
        /// Restricts this cue to events whose payload `kind` matches.
        /// Events without a `kind` payload never match a non-nil filter.
        public let kindFilter: BuildingKind?
        /// Keeps this cue from events whose payload `kind` matches.
        public let excludeKind: BuildingKind?

        public init(
            file: String = "",
            bus: AudioBus = .sfx,
            volume: Float? = nil,
            loop: Bool? = nil,
            spatialize: Bool? = nil,
            action: CueAction = .start,
            kindFilter: BuildingKind? = nil,
            excludeKind: BuildingKind? = nil
        ) {
            self.file = file
            self.bus = bus
            self.volume = volume
            self.loop = loop
            self.spatialize = spatialize
            self.action = action
            self.kindFilter = kindFilter
            self.excludeKind = excludeKind
        }

        public init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CueCodingKey.self)
            file = try container.decodeIfPresent(String.self, forKey: .file) ?? ""
            action = try container.decodeIfPresent(CueAction.self, forKey: .action) ?? .start
            // A stop cue plays nothing, so it may leave out the bus.
            bus = try action == .stop
                ? container.decodeIfPresent(AudioBus.self, forKey: .bus) ?? .loop
                : container.decode(AudioBus.self, forKey: .bus)
            volume = try container.decodeIfPresent(Float.self, forKey: .volume)
            loop = try container.decodeIfPresent(Bool.self, forKey: .loop)
            spatialize = try container.decodeIfPresent(Bool.self, forKey: .spatialize)
            kindFilter = try container.decodeIfPresent(BuildingKind.self, forKey: .kindFilter)
            excludeKind = try container.decodeIfPresent(BuildingKind.self, forKey: .excludeKind)
        }
    }

    /// Coding keys for `Cue`. Defined at the `Bindings` level rather than
    /// nested inside `Cue` to keep the type tree under SwiftLint's
    /// `nesting` rule (max 1 level deep).
    enum CueCodingKey: String, CodingKey {
        case file, bus, volume, loop, spatialize, action, kindFilter, excludeKind
    }

    public struct MusicSection: Codable, Sendable, Equatable {
        public let tracks: [MusicTrack]
        /// Shuffle policy. Only `"no-repeat-within-last-two"` is recognized
        /// today; future values can be added without breaking older clients
        /// because unknown values fall back to plain sequential playback.
        public let shuffle: String?
        public let gapSecondsBetweenTracks: Double?
        /// The title screen's theme. Spec: `audio-playback` / Music follows
        /// the title screen, the game and the season.
        public let title: MusicTrack?
        /// How long a context change crossfades, in seconds (default 3).
        public let crossfadeSeconds: Double?

        public init(
            tracks: [MusicTrack] = [],
            shuffle: String? = nil,
            gapSecondsBetweenTracks: Double? = nil,
            title: MusicTrack? = nil,
            crossfadeSeconds: Double? = nil
        ) {
            self.tracks = tracks
            self.shuffle = shuffle
            self.gapSecondsBetweenTracks = gapSecondsBetweenTracks
            self.title = title
            self.crossfadeSeconds = crossfadeSeconds
        }
    }

    public struct MusicTrack: Codable, Sendable, Equatable {
        public let file: String
        /// Seasons whose mood the track suits (`"winter"`); nil suits any.
        public let seasons: [String]?

        public init(file: String, seasons: [String]? = nil) {
            self.file = file
            self.seasons = seasons
        }

        public func suits(_ season: Season?) -> Bool {
            guard let seasons, let season else { return true }
            return seasons.contains("\(season)")
        }
    }

    /// Ambient bed paralleling `MusicSection`. When present and non-empty,
    /// `AudioStack` starts the first track as a loop cue on the `ambient`
    /// bus on the first non-empty `consume(events:)` call. Multi-track
    /// support is forwards-compatible with future shuffle policy.
    public struct AmbientSection: Codable, Sendable, Equatable {
        public let tracks: [MusicTrack]
        public let crossfadeSeconds: Double?
        /// A bed per season, keyed by the season's name (`"winter"`).
        /// With these, `AmbientScene` mixes by season and shore instead
        /// of looping `tracks`. Spec: `audio-playback` / Ambient beds
        /// follow season and shore.
        public let seasons: [String: String]?
        /// The bed that swells near the sea.
        public let coast: String?
        /// The bed heard over the coastal one by a harbour.
        public let harbour: String?
        /// The bed of a working town seen from above.
        public let murmur: String?

        public init(
            tracks: [MusicTrack] = [],
            crossfadeSeconds: Double? = nil,
            seasons: [String: String]? = nil,
            coast: String? = nil,
            harbour: String? = nil,
            murmur: String? = nil
        ) {
            self.tracks = tracks
            self.crossfadeSeconds = crossfadeSeconds
            self.seasons = seasons
            self.coast = coast
            self.harbour = harbour
            self.murmur = murmur
        }

        /// `seasons` keyed by `Season`; names that are no season are dropped.
        public var seasonFiles: [Season: String] {
            var files: [Season: String] = [:]
            for season in Season.allCases {
                if let file = seasons?["\(season)"] { files[season] = file }
            }
            return files
        }
    }

    public init(
        version: Int = 1,
        bindings: [String: [Cue]] = [:],
        music: MusicSection? = nil,
        ambient: AmbientSection? = nil,
        oneShotGaps: [String: Double]? = nil,
        loopsPerSound: Int? = nil,
        duckingEvents: [String]? = nil
    ) {
        self.version = version
        self.bindings = bindings
        self.music = music
        self.ambient = ambient
        self.oneShotGaps = oneShotGaps
        self.loopsPerSound = loopsPerSound
        self.duckingEvents = duckingEvents
    }

    /// Whether `dispatched` is important enough to lower the music.
    public func ducksMusic(for dispatched: DispatchedCue) -> Bool {
        guard dispatched.cue.bus == .sfx else { return false }
        guard let duckingEvents else { return true }
        return dispatched.event.map(duckingEvents.contains) ?? false
    }

    /// All cue + music + ambient file references in the bindings,
    /// flattened. Used by validators to check that every referenced file
    /// exists in the manifest and on disk. Cues with `action == .stop`
    /// contribute no file (their `file` is conventionally empty).
    public var allFilePaths: [String] {
        var paths: [String] = []
        for cues in bindings.values {
            for cue in cues where cue.action == .start && !cue.file.isEmpty {
                paths.append(cue.file)
            }
        }
        if let music {
            paths.append(contentsOf: music.tracks.map(\.file))
            if let title = music.title { paths.append(title.file) }
        }
        if let ambient {
            paths.append(contentsOf: ambient.tracks.map(\.file))
            paths.append(contentsOf: ambient.seasonFiles.values.sorted())
            paths.append(contentsOf: [ambient.coast, ambient.harbour, ambient.murmur].compactMap(\.self))
        }
        return paths
    }

    /// Errors surfaced by `validate(against:)`.
    public enum ValidationError: Error, Equatable, CustomStringConvertible {
        case unknownFile(String)

        public var description: String {
            switch self {
            case let .unknownFile(path):
                "bindings references file '\(path)' which has no manifest entry"
            }
        }
    }

    /// Verifies that every file path referenced by this bindings document
    /// has a corresponding `Manifest.Entry` with a matching `path`.
    public func validate(against manifest: Manifest) throws {
        let manifestPaths = Set(manifest.entries.map(\.path))
        for path in allFilePaths where !manifestPaths.contains(path) {
            throw ValidationError.unknownFile(path)
        }
    }

    /// Decode JSON `Data` and run validation against `manifest`.
    public static func load(from data: Data, manifest: Manifest) throws -> Bindings {
        let bindings = try JSONDecoder().decode(Bindings.self, from: data)
        try bindings.validate(against: manifest)
        return bindings
    }
}
