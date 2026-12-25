import CityCore
import CoreGraphics
import Foundation
import ImageIO
import SpriteKit
import Testing
@testable import CityRender2D

// #652: the roof lines, ground tiles and HUD icons ship as data, so no texture is read back. These keep the
// data equal to the atlas sprites. `make sprite-data` rewrites it.

private let package = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
private let atlas = package.appendingPathComponent("../../Resources/Kit.atlas").standardizedFileURL
private let shipped = package.appendingPathComponent("Sources/CityRender2D/Resources")
private let rewrites = ProcessInfo.processInfo.environment["UPDATE_SPRITE_DATA"] != nil

private func files() throws -> [String] {
    try FileManager.default.contentsOfDirectory(atPath: atlas.path).filter { $0.hasSuffix(".png") }.sorted()
}

/// The height of an image's topmost opaque row, as a fraction of its height.
private func contentTop(_ image: CGImage) throws -> Double {
    let (width, height) = (image.width, image.height)
    let context = try #require(CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ))
    context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    let pixels = try #require(context.data).bindMemory(to: UInt8.self, capacity: width * height * 4)
    // Row 0 of the bitmap is the image's top row.
    for row in 0 ..< height {
        for column in 0 ..< width where pixels[(row * width + column) * 4 + 3] > 32 {
            return Double(height - row) / Double(height)
        }
    }
    return 1
}

private func image(at url: URL) throws -> CGImage {
    let source = try #require(CGImageSourceCreateWithURL(url as CFURL, nil))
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
    for file in try files() where file.hasPrefix("building-") {
        let name = String(file.dropLast(4)).replacingOccurrences(of: "@2x", with: "")
        measured[name] = try (contentTop(image(at: atlas.appendingPathComponent(file))) * 10000).rounded() / 10000
    }
    try #require(measured.count > 500)
    if rewrites {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .prettyPrinted]
        try (encoder.encode(measured) + Data("\n".utf8)).write(to: shipped.appendingPathComponent("RoofLines.json"))
        return
    }
    let stale = Set(measured.keys).symmetricDifference(SpriteData.roofLines.keys)
        .union(measured.filter { abs($0.value - (SpriteData.roofLines[$0.key] ?? -1)) > 0.00005 }.keys)
    #expect(stale.isEmpty, "run `make sprite-data`: \(stale.sorted().prefix(5))")
}

@Test("the bundled ground tiles are copies of the atlas sprites")
func groundTilesMatchTheSprites() throws {
    let kinds = Set(GroundBackdropMap.Look.allCases.map(\.kind.rawValue)).sorted().joined(separator: "|")
    // A kind's own sprite, its seasons, variants and frames; not the transitions to another kind.
    let pattern = "^terrain-(\(kinds))(-(spring|summer|autumn|winter))?(-v[0-9]+)?(-[0-9]+)?(@2x)?\\.png$"
    let wanted = try files().filter { $0.range(of: pattern, options: .regularExpression) != nil }
    let tiles = shipped.appendingPathComponent("GroundTiles")
    if rewrites {
        try? FileManager.default.removeItem(at: tiles)
        for file in wanted {
            let folder = tiles.appendingPathComponent(file.contains("@2x") ? "2x" : "1x")
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try FileManager.default.copyItem(
                at: atlas.appendingPathComponent(file), to: folder.appendingPathComponent(file.replacingOccurrences(of: "@2x", with: ""))
            )
        }
        return
    }
    try #require(wanted.count > 20)
    for file in wanted {
        let scale = file.contains("@2x") ? 2 : 1
        let name = String(file.dropLast(4)).replacingOccurrences(of: "@2x", with: "")
        let copy = tiles.appendingPathComponent("\(scale)x/\(name).png")
        #expect(try Data(contentsOf: copy) == Data(contentsOf: atlas.appendingPathComponent(file)), "run `make sprite-data`: \(file)")
        #expect(SpriteData.groundTile(name, scale) != nil, "\(file) is not in the bundle")
    }
    let kept = try ["1x", "2x"].flatMap { try FileManager.default.contentsOfDirectory(atPath: tiles.appendingPathComponent($0).path) }
    #expect(kept.count == wanted.count, "run `make sprite-data`: a bundled tile is no longer in the atlas")
}

@Test("the bundled HUD icons are copies of the @2x atlas sprites")
func iconArtMatchesTheSprites() throws {
    // Port and shipyard have one sprite per facing; the HUD shows the south-facing one.
    let buildings = BuildingKind.allCases.map { "building-\($0.rawValue)" + ($0 == .port || $0 == .shipyard ? "-s" : "") }
    let wanted = buildings + Good.allCases.map { "good-\($0.rawValue)" } + ["ship-e-0"]
    let icons = shipped.appendingPathComponent("IconArt")
    if rewrites {
        try? FileManager.default.removeItem(at: icons)
        try FileManager.default.createDirectory(at: icons, withIntermediateDirectories: true)
        for name in wanted {
            try FileManager.default.copyItem(
                at: atlas.appendingPathComponent("\(name)@2x.png"), to: icons.appendingPathComponent("\(name).png")
            )
        }
        return
    }
    for name in wanted {
        let copy = icons.appendingPathComponent("\(name).png")
        let sprite = try Data(contentsOf: atlas.appendingPathComponent("\(name)@2x.png"))
        #expect((try? Data(contentsOf: copy)) == sprite, "run `make sprite-data`: \(name)")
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
