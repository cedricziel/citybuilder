import CityCore
import CityRender2D
import SwiftUI

/// Building sprites for the build rail, drawer and tool strip, shipped as
/// images (`SpriteData`): reading them back from the atlas texture can crash
/// (#652). Art-kit renders scale smoothly; legacy pixel art keeps the good
/// icons' crisp interpolation. Falls back to an SF Symbol when a sprite has
/// no image.
public enum BuildingIconLoader {
    /// Port and shipyard ship one sprite per facing; the rail shows the
    /// south-facing one.
    public static func textureName(for kind: BuildingKind) -> String {
        switch kind {
        case .port, .shipyard: "building-\(kind.rawValue)-s"
        default: "building-\(kind.rawValue)"
        }
    }

    /// The picture of a piece on its own: joined to nothing, a hedge running along.
    public static func textureName(for kind: DecorationKind, in culture: Culture) -> String {
        DecorArt.picture(northernTextureName(for: kind), in: culture)
    }

    private static func northernTextureName(for kind: DecorationKind) -> String {
        switch kind {
        case .paving: "decor-paving-c0"
        case .tree: "decor-tree"
        case .hedge: "decor-hedge-c5"
        case .flowerBed: "decor-bed-c0"
        case .lamp: "decor-lamp"
        case .bench: "decor-bench-s"
        case .statue: "decor-statue"
        case .fountain: "decor-fountain-operational-0"
        }
    }

    @MainActor private static var decorCache: [String: Image] = [:]

    @MainActor
    public static func image(for kind: DecorationKind, in culture: Culture) -> Image {
        let name = textureName(for: kind, in: culture)
        if let cached = decorCache[name] { return cached }
        let image = loadImage(named: name, interpolation: .high, fallback: "leaf.fill")
        decorCache[name] = image
        return image
    }

    @MainActor
    public static func image(for item: BuildItem, in culture: Culture) -> Image {
        switch item {
        case let .building(kind): image(for: kind)
        case let .decoration(kind): image(for: kind, in: culture)
        }
    }

    public static func interpolation(for item: BuildItem) -> Image.Interpolation {
        item.building.map { interpolation(for: $0) } ?? .high
    }

    /// Smooth for linearly filtered kit renders, which nearest scaling turns jaggy; crisp for pixel art.
    public static func interpolation(for kind: BuildingKind) -> Image.Interpolation {
        TextureFiltering.mode(for: textureName(for: kind)) == .linear ? .high : GoodIconLoader.pixelArtInterpolation
    }

    public static func fallbackSymbolName(for kind: BuildingKind) -> String {
        kind == .road ? "road.lanes" : "building.2.fill"
    }

    /// One image per kind, built on first use: view bodies ask for these on
    /// every 10 Hz HUD refresh.
    @MainActor private static var cache: [BuildingKind: Image] = [:]

    @MainActor static var cachedKinds: Set<BuildingKind> {
        Set(cache.keys)
    }

    @MainActor
    public static func image(for kind: BuildingKind) -> Image {
        if let cached = cache[kind] { return cached }
        let image = loadImage(for: kind)
        cache[kind] = image
        return image
    }

    /// Reads and crops every building's icon off the main thread, so that opening Build for the
    /// first time does not (#924).
    @MainActor static func prepare() async {
        let missing = BuildingKind.allCases.filter { cache[$0] == nil }
        let art = await Task.detached(priority: .utility) {
            missing.map { ($0, SpriteData.icon(textureName(for: $0)).map(croppedToBuilding)) }
        }.value
        for (kind, art) in art where cache[kind] == nil {
            cache[kind] = image(of: art, interpolation: interpolation(for: kind), fallback: fallbackSymbolName(for: kind))
        }
    }

    /// The ship heading east, for a list's row.
    @MainActor static let ship = loadImage(named: "ship-e-0", interpolation: .high, fallback: "ferry.fill")

    @MainActor
    private static func loadImage(for kind: BuildingKind) -> Image {
        loadImage(named: textureName(for: kind), interpolation: interpolation(for: kind), fallback: fallbackSymbolName(for: kind))
    }

    @MainActor
    private static func loadImage(named name: String, interpolation: Image.Interpolation, fallback: String) -> Image {
        image(of: SpriteData.icon(name).map(croppedToBuilding), interpolation: interpolation, fallback: fallback)
    }

    private static func image(of art: CGImage?, interpolation: Image.Interpolation, fallback: String) -> Image {
        guard let art else { return Image(systemName: fallback) }
        return Image(decorative: art, scale: 1).interpolation(interpolation)
    }

    /// The lowest alpha of a building pixel. The baked shadow is translucent (the rig's shadow colour
    /// is 55% opaque, about 140 of 255) and the building's anti-aliased edges stay above 230.
    static let buildingAlpha: UInt8 = 192

    /// `image` cut to its building and plot. A sprite is wider than its building where its shadow needs
    /// room, and an icon scaled to fit would shrink by that margin, so the shadow is left out of the bounds.
    static func croppedToBuilding(_ image: CGImage) -> CGImage {
        let width = image.width, height = image.height
        guard let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ), let data = context.data
        else { return image }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        let alpha = data.assumingMemoryBound(to: UInt8.self)
        var minX = width, maxX = -1, minY = height, maxY = -1
        for row in 0 ..< height {
            for column in 0 ..< width where alpha[(row * width + column) * 4 + 3] >= buildingAlpha {
                minX = min(minX, column)
                maxX = max(maxX, column)
                minY = min(minY, row)
                maxY = max(maxY, row)
            }
        }
        guard maxX >= minX, maxY >= minY else { return image }
        // The bitmap's rows run top to bottom, as `cropping(to:)` expects.
        return image.cropping(to: CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)) ?? image
    }
}
