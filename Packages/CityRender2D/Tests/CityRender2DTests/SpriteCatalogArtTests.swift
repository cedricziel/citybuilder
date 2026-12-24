import Foundation
import Testing
@testable import CityRender2D

// Spec `sprite-asset-pipeline`: every catalogued sprite has art. The package's test bundle has no
// atlases, so this reads the committed PNGs the apps build theirs from.

private let resources = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent().deletingLastPathComponent()
    .appendingPathComponent("Resources")

/// The names with no PNG in the atlas they are drawn from. Names match by case, as atlases do,
/// whatever the file system does.
private func namesWithoutArt(_ names: [String]) throws -> [String] {
    var files: [String: Set<String>] = [:]
    for atlas in [SpriteAtlasRouting.kitAtlasName, SpriteAtlasRouting.iconsAtlasName] {
        let folder = resources.appendingPathComponent("\(atlas).atlas")
        files[atlas] = try Set(FileManager.default.contentsOfDirectory(atPath: folder.path))
    }
    return names.filter { name in
        guard let atlas = SpriteAtlasRouting.atlasName(for: name) else { return true }
        return files[atlas]?.contains("\(name).png") != true
    }
}

@Test("scenario: every catalogued sprite has art")
func everyCataloguedSpriteHasArt() throws {
    let missing = try namesWithoutArt(SpriteAtlas.catalogSpriteNames)
    #expect(missing.isEmpty, "no PNG for \(missing.sorted().joined(separator: ", "))")
}

@Test("scenario: a catalogued name without art is reported")
func nameWithoutArtIsReported() throws {
    let names = ["building-house", "building-not-real", "Building-House", "not-a-sprite"]
    #expect(try namesWithoutArt(names) == ["building-not-real", "Building-House", "not-a-sprite"])
}
