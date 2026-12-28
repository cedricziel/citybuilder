/// The sand and surf of winter: what the tiles are called and where they are packed. Held with the snow
/// overlays. `scripts/art/terrain_tiles.py` draws them. Spec: `rendering-2_5d` / Terrain shows the season.
enum WinterShore {
    static let atlasName = "SnowShore"

    /// Every tile in the atlas, for loading ahead of winter.
    static let names = ["terrain-beach-winter", "terrain-beach-winter-0", "terrain-beach-winter-1"]
        + (0 ... 15).map { "terrain-beach-water-t\($0)-winter" }

    /// A grass shore changes with winter too, but belongs to the grass and stays with the building art.
    static func isWinter(_ name: String) -> Bool {
        name.hasPrefix("terrain-beach-") && (name.hasSuffix("-winter") || name.hasPrefix("terrain-beach-winter-"))
    }
}
