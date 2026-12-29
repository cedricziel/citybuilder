/// The decorations' sprites: what they are called and where they are packed. Each has a winter twin of the
/// same size that takes its place, held with the snow overlays. `Tools/IsoKit` renders both.
/// Spec: `rendering-2_5d` / Decorations follow the season and the night.
///
/// No app target lists the two atlases yet: they ship once the map draws decorations.
enum DecorArt {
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

    /// The winter twin of a decoration; nil for any other sprite. Every frame of running water freezes to the same one.
    static func winterName(for picture: String) -> String? {
        guard picture.hasPrefix(prefix), !isWinter(picture), picture != lampLight else { return nil }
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
