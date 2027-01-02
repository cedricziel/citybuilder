import CityCore
import CoreGraphics
import Foundation
import ImageIO
import SpriteKit
import Testing
import UniformTypeIdentifiers
@testable import CityRender2D

// #652: the roof lines, ground tiles and HUD icons ship as data, so no texture is read back. These keep the
// data equal to the atlas sprites. `make sprite-data` rewrites it.

private let package = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
private let atlas = package.appendingPathComponent("../../Resources/Kit.atlas").standardizedFileURL
private let shoreAtlas = package.appendingPathComponent("../../Resources/SnowShore.atlas").standardizedFileURL
/// The decorations that rise far enough to stand in front of a light, summer and winter.
private let decorAtlases = ["Decor", "SnowDecor"].map {
    package.appendingPathComponent("../../Resources/\($0).atlas").standardizedFileURL
}

private func decorCovers() throws -> [URL] {
    try decorAtlases.flatMap { folder in
        try FileManager.default.contentsOfDirectory(atPath: folder.path)
            .filter { $0.range(of: "^decor-(tree|hedge|lamp|bench|statue|fountain)", options: .regularExpression) != nil }
            .filter { !$0.hasPrefix("decor-lamp-light") && $0.range(of: "-operational-[1-9]", options: .regularExpression) == nil }
            .sorted().map { folder.appendingPathComponent($0) }
    }
}

/// The @2x sprite an icon is copied from.
private func iconSource(_ name: String) -> URL {
    (name.hasPrefix("decor-") ? decorAtlases[0] : atlas).appendingPathComponent("\(name)@2x.png")
}

/// The lightness of the baked ground shadow's pixels, which are translucent and near black. An object's
/// own black edges are darker, and its lit edges lighter.
private let shadowTones = 30 ..< 80

/// A sprite without the shadow it casts on the ground. An icon stands on parchment, where the shadow,
/// cut off at the icon's bounds, reads as a grey block.
private func withoutGroundShadow(_ image: CGImage) throws -> CGImage {
    var pixels = try rgba(image)
    for start in stride(from: 0, to: pixels.count, by: 4) {
        let alpha = Int(pixels[start + 3])
        guard alpha > 0, alpha < 192 else { continue }
        let tone = Int(pixels[start ..< start + 3].max() ?? 0) * 255 / alpha
        if shadowTones.contains(tone) { pixels.replaceSubrange(start ..< start + 4, with: [0, 0, 0, 0]) }
    }
    let context = try bitmap(width: image.width, height: image.height)
    try #require(context.data).copyMemory(from: pixels, byteCount: pixels.count)
    return try #require(context.makeImage())
}

/// The file an icon is shipped as: the sprite itself, or for a decoration the sprite without its ground shadow.
private func iconFile(_ name: String) throws -> Data {
    guard name.hasPrefix("decor-") else { return try Data(contentsOf: iconSource(name)) }
    let data = NSMutableData()
    let destination = try #require(CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil))
    try CGImageDestinationAddImage(destination, withoutGroundShadow(image(at: iconSource(name))), nil)
    try #require(CGImageDestinationFinalize(destination))
    return data as Data
}

private func bitmap(width: Int, height: Int) throws -> CGContext {
    try #require(CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ))
}

/// An image's premultiplied pixels, row 0 at the top.
private func rgba(_ image: CGImage) throws -> [UInt8] {
    let context = try bitmap(width: image.width, height: image.height)
    context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    let count = image.width * image.height * 4
    return try Array(UnsafeBufferPointer(start: #require(context.data).bindMemory(to: UInt8.self, capacity: count), count: count))
}

private let shipped = package.appendingPathComponent("Sources/CityRender2D/Resources")
private let rewrites = ProcessInfo.processInfo.environment["UPDATE_SPRITE_DATA"] != nil

func atlasFiles() throws -> [String] {
    try FileManager.default.contentsOfDirectory(atPath: atlas.path).filter { $0.hasSuffix(".png") }.sorted()
}

/// The height of an image's topmost opaque row, as a fraction of its height.
private func contentTop(_ image: CGImage) throws -> Double {
    guard let first = try alpha(image).firstIndex(where: { $0 > 32 }) else { return 1 }
    return Double(image.height - first / image.width) / Double(image.height)
}

/// The alpha of an image's pixels, row 0 at the top.
private func alpha(_ image: CGImage) throws -> [UInt8] {
    let pixels = try rgba(image)
    return stride(from: 3, to: pixels.count, by: 4).map { pixels[$0] }
}

/// The box, in points from the bottom left, of a sprite's pixels that show at all.
private func litBox(_ image: CGImage, scale: Int) throws -> [Double] {
    let (pixels, width, height) = try (alpha(image), image.width, image.height)
    let lit = pixels.indices.filter { pixels[$0] > 0 }
    let columns = lit.map { $0 % width }, rows = lit.map { $0 / width }
    guard let left = columns.min(), let right = columns.max(), let top = rows.min(), let bottom = rows.max() else { return [0, 0, 0, 0] }
    let points = { (pixels: Int) in Double(pixels) / Double(scale) }
    return [points(left), points(height - bottom - 1), points(right + 1 - left), points(bottom + 1 - top)]
}

func atlasImage(_ file: String) throws -> CGImage {
    try image(at: atlas.appendingPathComponent(file))
}

private func image(at url: URL) throws -> CGImage {
    try image(from: Data(contentsOf: url))
}

private func image(from data: Data) throws -> CGImage {
    let source = try #require(CGImageSourceCreateWithData(data as CFData, nil))
    return try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
}

@Test("the roof line is the sprite's opaque top, not its cell's headroom")
func theRoofLineIsTheOpaqueTop() throws {
    let context = try #require(CGContext(
        data: nil, width: 4, height: 10, bitsPerComponent: 8, bytesPerRow: 16,
        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ))
    // Opaque bottom 6 rows (CoreGraphics' origin is bottom-left), clear headroom above.
    context.setFillColor(CGColor(red: 1, green: 0, blue: 0, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: 4, height: 6))
    #expect(try abs(contentTop(#require(context.makeImage())) - 0.6) < 0.001)
}

@Test("the shipped roof lines are those of the building sprites")
func roofLinesMatchTheSprites() throws {
    var measured: [String: Double] = [:]
    // Sorted, a sprite's @2x file comes after its 1x one and wins.
    for file in try atlasFiles() where file.hasPrefix("building-") {
        let name = String(file.dropLast(4)).replacingOccurrences(of: "@2x", with: "")
        measured[name] = try (contentTop(atlasImage(file)) * 10000).rounded() / 10000
    }
    try #require(measured.count > 500)
    try expectShipped(measured, as: "RoofLines", is: SpriteData.roofLines)
}

@Test("a lit box holds whatever shows")
func litBoxesAreMeasured() throws {
    let context = try #require(CGContext(
        data: nil, width: 8, height: 10, bitsPerComponent: 8, bytesPerRow: 32,
        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ))
    // At 2 px per point: a solid 2 pt block on the left, a faint speck on the right.
    context.setFillColor(CGColor(red: 1, green: 0, blue: 0, alpha: 1))
    context.fill(CGRect(x: 0, y: 2, width: 4, height: 4))
    context.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 0.25))
    context.fill(CGRect(x: 6, y: 0, width: 2, height: 2))
    let image = try #require(context.makeImage())
    #expect(try litBox(image, scale: 2) == [0, 0, 4, 3])
}

/// What `make sprite-data` writes to `name`.json, compared with what ships.
private func expectShipped<Value: Codable & Equatable>(_ measured: [String: Value], as name: String, is kept: [String: Value]) throws {
    if rewrites {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .prettyPrinted]
        try (encoder.encode(measured) + Data("\n".utf8)).write(to: shipped.appendingPathComponent("\(name).json"))
        return
    }
    let stale = Set(measured.keys).symmetricDifference(kept.keys).union(measured.filter { $0.value != kept[$0.key] }.keys)
    #expect(stale.isEmpty, "run `make sprite-data`: \(stale.sorted().prefix(5))")
}

@Test("the shipped light art, lit boxes and cover masks are those of the sprites")
func nightLightDataMatchesTheSprites() throws {
    // What can stand in front of a light: buildings at rest, which is their first operational frame, trees,
    // rocks and the taller decorations.
    let pattern = "^(building-|terrain-(forest|mountain)-(sparse|medium|dense|peak))"
    let sprites = try atlasFiles().filter { $0.range(of: pattern, options: .regularExpression) != nil }
    let lights = sprites.filter { $0.contains("-lights") }
    let covers = try sprites.filter {
        !$0.contains("-lights") && $0.range(of: "-operational-[1-9]", options: .regularExpression) == nil
    }.map { atlas.appendingPathComponent($0) } + decorCovers()
    let lightFolder = shipped.appendingPathComponent("Lights"), maskFolder = shipped.appendingPathComponent("Masks")
    let path = { (folder: URL, file: String) in
        let scale = folder.appendingPathComponent(file.contains("@2x") ? "2x" : "1x")
        return scale.appendingPathComponent(file.replacingOccurrences(of: "@2x", with: ""))
    }
    var boxes: [String: [Double]] = [:]
    // Sorted, a sprite's @2x file comes after its 1x one and wins.
    for file in lights {
        let name = String(file.dropLast(4)).replacingOccurrences(of: "@2x", with: "")
        boxes[name] = try litBox(atlasImage(file), scale: file.contains("@2x") ? 2 : 1)
    }
    try #require(covers.count > 500 && boxes.count > 100)
    try expectShipped(boxes, as: "LitBoxes", is: SpriteData.litBoxes)
    if rewrites {
        for folder in [lightFolder, maskFolder] {
            try? FileManager.default.removeItem(at: folder)
            for scale in ["1x", "2x"] {
                try FileManager.default.createDirectory(at: folder.appendingPathComponent(scale), withIntermediateDirectories: true)
            }
        }
        for file in lights {
            try FileManager.default.copyItem(at: atlas.appendingPathComponent(file), to: path(lightFolder, file))
        }
        for source in covers {
            try writeMask(image(at: source), to: path(maskFolder, source.lastPathComponent))
        }
        return
    }
    let staleLights = try lights.filter { file in
        try (try? Data(contentsOf: path(lightFolder, file))) != Data(contentsOf: atlas.appendingPathComponent(file))
    }
    #expect(staleLights.isEmpty, "run `make sprite-data`: \(staleLights.prefix(5))")
    let staleMasks = try covers.filter { source in
        let file = source.lastPathComponent
        let name = String(file.dropLast(4)).replacingOccurrences(of: "@2x", with: "")
        let mask = SpriteData.coverMask(name, scale: file.contains("@2x") ? 2 : 1).flatMap(AlphaMask.init)
        return try mask?.alpha != alpha(image(at: source))
    }
    #expect(staleMasks.isEmpty, "run `make sprite-data`: \(staleMasks.prefix(5))")
    for (folder, files) in [(lightFolder, lights), (maskFolder, covers.map(\.lastPathComponent))] {
        let kept = try ["1x", "2x"].flatMap { try FileManager.default.contentsOfDirectory(atPath: folder.appendingPathComponent($0).path) }
        #expect(kept.count == files.count, "run `make sprite-data`: \(folder.lastPathComponent) holds what the atlas no longer does")
    }
}

/// An image's alpha as a grey PNG.
private func writeMask(_ image: CGImage, to url: URL) throws {
    let provider = try #require(CGDataProvider(data: Data(alpha(image)) as CFData))
    let grey = try #require(CGImage(
        width: image.width, height: image.height, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: image.width,
        space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
        provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent
    ))
    let destination = try #require(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
    CGImageDestinationAddImage(destination, grey, nil)
    try #require(CGImageDestinationFinalize(destination))
}

@Test("the bundled ground tiles are copies of the atlas sprites")
func groundTilesMatchTheSprites() throws {
    let kinds = Set(GroundBackdropMap.Look.allCases.map(\.kind.rawValue)).sorted().joined(separator: "|")
    // A kind's own sprite, its seasons, variants and frames; not the transitions to another kind.
    let pattern = "^terrain-(\(kinds))(-(spring|summer|autumn|winter))?(-v[0-9]+)?(-[0-9]+)?(@2x)?\\.png$"
    let shore = try FileManager.default.contentsOfDirectory(atPath: shoreAtlas.path)
    let wanted = try (atlasFiles() + shore).filter { $0.range(of: pattern, options: .regularExpression) != nil }
    func source(_ file: String) -> URL {
        (shore.contains(file) ? shoreAtlas : atlas).appendingPathComponent(file)
    }
    let tiles = shipped.appendingPathComponent("GroundTiles")
    if rewrites {
        try? FileManager.default.removeItem(at: tiles)
        for file in wanted {
            let folder = tiles.appendingPathComponent(file.contains("@2x") ? "2x" : "1x")
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try FileManager.default.copyItem(
                at: source(file), to: folder.appendingPathComponent(file.replacingOccurrences(of: "@2x", with: ""))
            )
        }
        return
    }
    try #require(wanted.count > 20)
    for file in wanted {
        let scale = file.contains("@2x") ? 2 : 1
        let name = String(file.dropLast(4)).replacingOccurrences(of: "@2x", with: "")
        let copy = tiles.appendingPathComponent("\(scale)x/\(name).png")
        #expect(try Data(contentsOf: copy) == Data(contentsOf: source(file)), "run `make sprite-data`: \(file)")
        #expect(SpriteData.groundTile(name, scale) != nil, "\(file) is not in the bundle")
    }
    let kept = try ["1x", "2x"].flatMap { try FileManager.default.contentsOfDirectory(atPath: tiles.appendingPathComponent($0).path) }
    #expect(kept.count == wanted.count, "run `make sprite-data`: a bundled tile is no longer in the atlas")
}

@Test("the bundled HUD icons are the @2x atlas sprites, decorations without their ground shadow")
func iconArtMatchesTheSprites() throws {
    // Port and shipyard have one sprite per facing; the HUD shows the south-facing one.
    let buildings = BuildingKind.allCases.map { "building-\($0.rawValue)" + ($0 == .port || $0 == .shipyard ? "-s" : "") }
    let pieces = [
        "decor-paving-c0", "decor-tree", "decor-hedge-c5", "decor-bed-c0", "decor-lamp", "decor-bench-s", "decor-statue",
        "decor-fountain-operational-0"
    ]
    // Each culture's own tree, lamp, statue and fountain.
    let cultured = ["decor-tree", "decor-lamp", "decor-statue", "decor-fountain-operational-0"]
    let own = Culture.allCases.filter { $0 != .northernEuropean }.flatMap { culture in
        cultured.map { DecorArt.picture($0, in: culture) }
    }
    let wanted = buildings + Good.allCases.map { "good-\($0.rawValue)" } + ["ship-e-0"] + pieces + own
    let icons = shipped.appendingPathComponent("IconArt")
    if rewrites {
        try? FileManager.default.removeItem(at: icons)
        try FileManager.default.createDirectory(at: icons, withIntermediateDirectories: true)
        for name in wanted {
            try iconFile(name).write(to: icons.appendingPathComponent("\(name).png"))
        }
        return
    }
    for name in wanted {
        let copy = icons.appendingPathComponent("\(name).png")
        // Pixels, not bytes: the encoder may differ between systems.
        let shipped = try rgba(image(at: copy))
        let wanted = try rgba(image(from: iconFile(name)))
        #expect(shipped == wanted, "run `make sprite-data`: \(name)")
        #expect(SpriteData.icon(name) != nil, "\(name) is not in the bundle")
    }
    let kept = try FileManager.default.contentsOfDirectory(atPath: icons.path)
    #expect(kept.count == wanted.count, "run `make sprite-data`: a bundled icon is no longer used")
}

@MainActor
@Test("an icon stands on the roof line shipped for its building's sprite")
func anIconStandsOnTheShippedRoofLine() throws {
    let (name, top) = try #require(SpriteData.roofLines.first { $0.value < 0.9 })
    let texture = SKTexture()
    SpriteAtlas.stub([name: texture])
    defer { SpriteAtlas.stub([:]) }
    let sprite = SKSpriteNode(texture: texture, size: CGSize(width: 100, height: 100))
    #expect(abs(StatusIcons.restPosition(on: sprite, scale: 1).y - (100 * top + StatusIcons.lift)) < 0.001)
}
