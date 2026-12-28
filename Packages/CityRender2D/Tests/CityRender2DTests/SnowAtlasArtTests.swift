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
    .filter { $0.hasPrefix("Snow") && $0.hasSuffix(".atlas") }.sorted()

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
