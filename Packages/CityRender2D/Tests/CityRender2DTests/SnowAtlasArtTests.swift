import CityCore
import CoreGraphics
import Foundation
import ImageIO
import Testing
@testable import CityRender2D

// The committed snow overlays (#867): packed where the renderer looks, and fitting what they lie on.

private let resources = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent().deletingLastPathComponent()
    .appendingPathComponent("Resources")

private func pngs(in atlas: String) -> [String] {
    let names = (try? FileManager.default.contentsOfDirectory(atPath: resources.appendingPathComponent(atlas).path)) ?? []
    return names.filter { $0.hasSuffix(".png") }.map { String($0.dropLast(4)) }.sorted()
}

private func size(of file: String) -> CGSize? {
    let url = resources.appendingPathComponent(file + ".png")
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
          let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
          let width = properties[kCGImagePropertyPixelWidth] as? Int, let height = properties[kCGImagePropertyPixelHeight] as? Int
    else { return nil }
    return CGSize(width: width, height: height)
}

private let atlases = ((try? FileManager.default.contentsOfDirectory(atPath: resources.path)) ?? [])
    .filter { $0.hasPrefix("Snow") && $0.hasSuffix(".atlas") && !["SnowDecor.atlas", "SnowRoads.atlas", "SnowShore.atlas"].contains($0) }
    .sorted()

@Test("every snow overlay is in the atlas the renderer asks, at both scales, sized as its sprite")
func overlaysFitTheirSprites() {
    #expect(!atlases.isEmpty)
    let kit = Set(pngs(in: "Kit.atlas"))
    for atlas in atlases {
        let files = Set(pngs(in: atlas))
        for file in files {
            let twoX = file.hasSuffix("@2x"), name = twoX ? String(file.dropLast(3)) : file, scale = twoX ? "@2x" : ""
            #expect(SpriteAtlasRouting.atlasName(for: name).map { $0 + ".atlas" } == atlas, "\(file) in \(atlas)")
            #expect(files.contains(twoX ? name : name + "@2x"), "\(file) has no twin")
            let base = SnowArt.base(of: name)
            guard let under = [base, base + "-operational-0"].map({ $0 + scale }).first(where: kit.contains) else {
                Issue.record("\(file) lies on no sprite")
                continue
            }
            #expect(size(of: "\(atlas)/\(file)") == size(of: "Kit.atlas/\(under)"), "\(file)")
        }
    }
}

@Test("every road sprite has its winter twin, in the atlas the renderer asks, at both scales and the same size")
func everyRoadHasAWinterTwin() {
    let roads = pngs(in: "Kit.atlas").filter { $0.hasPrefix("building-road") }
    let masks = RoadLinks.allMasks.flatMap { mask in [false, true].map { RoadLink(mask: mask, plaza: $0).assetName } }
    #expect(Set(masks).isSubset(of: Set(roads)))
    let winter = Set(pngs(in: "SnowRoads.atlas"))
    var twins: Set<String> = []
    for file in roads {
        let twoX = file.hasSuffix("@2x"), name = twoX ? String(file.dropLast(3)) : file
        guard let twin = WinterRoad.name(for: name).map({ $0 + (twoX ? "@2x" : "") }), winter.contains(twin) else {
            Issue.record("\(file) has no winter twin")
            continue
        }
        twins.insert(twin)
        #expect(SpriteAtlasRouting.atlasName(for: WinterRoad.name(for: name) ?? "") == "SnowRoads")
        #expect(size(of: "SnowRoads.atlas/\(twin)") == size(of: "Kit.atlas/\(file)"), "\(twin)")
    }
    #expect(winter.subtracting(twins).sorted() == [])
}

@Test("every sand and surf tile has its winter twin, at both scales and the same size")
func everyShoreTileHasAWinterTwin() {
    let summer = pngs(in: "Kit.atlas").filter { $0.hasPrefix("terrain-beach") }
    #expect(!summer.isEmpty)
    var twins: Set<String> = []
    for file in summer {
        let twoX = file.hasSuffix("@2x"), name = twoX ? String(file.dropLast(3)) : file
        let parts = name.split(separator: "-").map(String.init)
        let twin = parts.last.flatMap(Int.init).map { "terrain-beach-winter-\($0)" } ?? name + "-winter"
        #expect(WinterShore.names.contains(twin), "\(twin)")
        #expect(SpriteAtlasRouting.atlasName(for: twin) == "SnowShore")
        let packed = twin + (twoX ? "@2x" : "")
        twins.insert(packed)
        #expect(size(of: "SnowShore.atlas/\(packed)") == size(of: "Kit.atlas/\(file)"), "\(packed)")
    }
    #expect(Set(pngs(in: "SnowShore.atlas")) == twins)
    #expect(!WinterShore.isWinter("terrain-grass-beach-t3-winter"))
}

@Test("every decoration has its winter twin, at both scales and the same size")
func everyDecorationHasAWinterTwin() {
    let summer = pngs(in: "Decor.atlas")
    let shapes = ["paving", "hedge", "bed"].flatMap { kind in (0 ..< 16).map { "decor-\(kind)-c\($0)" } }
    let trees = ["decor-tree", "decor-tree-v1", "decor-tree-v2"]
    let street = ["decor-lamp", "decor-bench-s", "decor-bench-e", "decor-statue", "decor-fountain", DecorArt.lampLight]
    let water = (0 ..< 4).map { "decor-fountain-operational-\($0)" }
    // Each culture has its own three trees, lamp, lamp light, statue and fountain.
    let own: [String] = trees + water + ["decor-lamp", "decor-statue", "decor-fountain", DecorArt.lampLight]
    let cultured: [String] = Culture.allCases.filter { $0 != .northernEuropean }.flatMap { culture in
        own.map { DecorArt.picture($0, in: culture) }
    }
    #expect(Set((shapes + trees + street + water + cultured).flatMap { [$0, "\($0)@2x"] }).isSubset(of: Set(summer)))
    var twins: Set<String> = []
    for file in summer {
        let twoX = file.hasSuffix("@2x"), name = twoX ? String(file.dropLast(3)) : file
        #expect(SpriteAtlasRouting.atlasName(for: name) == "Decor" && TextureFiltering.mode(for: name) == .linear, "\(name)")
        guard let twin = DecorArt.winterName(for: name) else {
            #expect(name.hasPrefix(DecorArt.lampLight))
            continue
        }
        #expect(SpriteAtlasRouting.atlasName(for: twin) == "SnowDecor" && TextureFiltering.mode(for: twin) == .linear, "\(twin)")
        // Every frame of a fountain's water freezes to one picture.
        #expect(DecorArt.summer(of: twin) == (name.range(of: "-operational-").map { String(name[..<$0.lowerBound]) } ?? name))
        let packed = twin + (twoX ? "@2x" : "")
        twins.insert(packed)
        #expect(size(of: "SnowDecor.atlas/\(packed)") == size(of: "Decor.atlas/\(file)"), "\(packed)")
    }
    #expect(Set(pngs(in: "SnowDecor.atlas")) == twins)
}

@Test("every building that takes snow has its overlay")
func everyBuildingHasSnow() {
    let covered = Set(atlases.flatMap(pngs).map { $0.hasSuffix("@2x") ? String($0.dropLast(3)) : $0 })
    let pictures = pngs(in: "Kit.atlas").filter { !$0.hasSuffix("@2x") && !$0.contains("-lights") }
    let wanted = Set(pictures.compactMap { SnowArt.name(for: $0) })
    #expect(wanted.subtracting(covered).sorted() == [])
}

@Test("a patched building has a patch for its still and for every frame")
func patchesAreComplete() {
    let patched = Set(atlases.flatMap(pngs).filter { $0.hasSuffix("-patch-snow") }.map(SnowArt.base(of:)))
    #expect(patched.contains("building-windmill"))
    let kit = Set(pngs(in: "Kit.atlas"))
    for name in patched {
        let still = name.range(of: "-operational-").map { String(name[..<$0.lowerBound]) } ?? name
        let pictures = kit.filter { $0 == still || $0.range(of: "^\(still)-operational-[0-9]+$", options: .regularExpression) != nil }
        #expect(pictures.subtracting(patched).sorted() == [], "\(still)")
    }
}
