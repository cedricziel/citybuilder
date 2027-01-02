import CityCore

/// The decorations' sprites: what they are called and where they are packed. Each has a winter twin of the
/// same size that takes its place, held with the snow overlays. `Tools/IsoKit` renders both.
/// Spec: `rendering-2_5d` / Decorations follow the season and the night, and follow the culture.
public enum DecorArt {
    static let atlasName = "Decor"
    static let winterAtlasName = "SnowDecor"
    private static let prefix = "decor-"
    private static let suffix = "-winter"

    /// The light of a lamp, added over the night shade in every season, so it has no twin.
    static let lampLight = "decor-lamp-light"
    static let stems = [
        "decor-paving", "decor-hedge", "decor-bed", "decor-tree", "decor-lamp", "decor-bench-s", "decor-bench-e",
        "decor-statue", "decor-fountain", lampLight
    ]

    /// The pieces each culture draws in its own way. The rest look the same everywhere. The lamp's light
    /// comes first, as its name starts like the lamp's.
    private static let cultured = [lampLight, "decor-tree", "decor-lamp", "decor-statue", "decor-fountain"]

    /// The stems of the Mediterranean, East Asian and Middle Eastern pieces.
    static let cultureStems = Culture.allCases.filter { $0 != .northernEuropean }.flatMap { culture in
        cultured.map { DecorArt.picture($0, in: culture) }
    }

    /// What `culture` calls `picture`: `decor-tree-v1` is `decor-tree-east-asian-v1` in an East Asian town.
    /// The northern pictures have the plain names.
    public static func picture(_ picture: String, in culture: Culture) -> String {
        guard culture != .northernEuropean, let stem = cultured.first(where: picture.hasPrefix) else { return picture }
        return "\(stem)-\(culture.rawValue)\(picture.dropFirst(stem.count))"
    }

    /// The winter twin of a decoration; nil for any other sprite. Every frame of running water freezes to the same one.
    static func winterName(for picture: String) -> String? {
        guard picture.hasPrefix(prefix), !isWinter(picture), !picture.hasPrefix(lampLight) else { return nil }
        return (picture.range(of: "-operational-").map { String(picture[..<$0.lowerBound]) } ?? picture) + suffix
    }

    static func isWinter(_ name: String) -> Bool {
        name.hasPrefix(prefix) && name.hasSuffix(suffix)
    }

    /// The sprite a winter twin stands in for.
    static func summer(of name: String) -> String {
        String(name.dropLast(isWinter(name) ? suffix.count : 0))
    }

    static func atlas(for name: String) -> String? {
        guard name.hasPrefix(prefix) else { return nil }
        return isWinter(name) ? winterAtlasName : atlasName
    }
}
