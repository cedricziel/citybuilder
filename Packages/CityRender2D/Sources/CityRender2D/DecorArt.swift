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

    static let stems = ["decor-paving", "decor-hedge", "decor-bed", "decor-tree"]

    /// The winter twin of a decoration; nil for any other sprite.
    static func winterName(for picture: String) -> String? {
        picture.hasPrefix(prefix) && !isWinter(picture) ? picture + suffix : nil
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
