/// The frozen road tiles of winter: what they are called and where they are packed. Each road sprite
/// has a twin of the same shape, held with the snow overlays. `scripts/art/roads.py` draws both.
/// Spec: `rendering-2_5d` / Roads freeze in winter.
enum WinterRoad {
    static let atlasName = "SnowRoads"
    private static let suffix = "-winter"

    /// The winter twin of a road sprite; nil for any other sprite.
    static func name(for picture: String) -> String? {
        picture.hasPrefix("building-road") && !isWinter(picture) ? picture + suffix : nil
    }

    static func isWinter(_ name: String) -> Bool {
        name.hasPrefix("building-road") && name.hasSuffix(suffix)
    }

    /// The sprite a winter tile stands in for.
    static func summer(of name: String) -> String {
        String(name.dropLast(isWinter(name) ? suffix.count : 0))
    }
}
