import CityCore
import SpriteKit
import Testing
@testable import CityRender2D

// Issue #476: a season change copied every image back from the GPU once per cell.

/// A 128 x 64 tile of noise, half of it see-through, so a wrong, missing or reordered image changes pixels.
private func tileTexture(_ seed: UInt64) -> SKTexture {
    var state = seed
    var bytes = [UInt8](repeating: 0, count: 128 * 64 * 4)
    for index in stride(from: 0, to: bytes.count, by: 4) {
        state = state &* 6_364_136_223_846_793_005 &+ 1
        guard state >> 63 == 0 else { continue }
        bytes.replaceSubrange(
            index ..< index + 4,
            with: [UInt8(state >> 16 & 0xFF), UInt8(state >> 24 & 0xFF), UInt8(state >> 32 & 0xFF), 255]
        )
    }
    return SKTexture(data: Data(bytes), size: CGSize(width: 128, height: 64))
}

/// Two looks over three frames, sharing images between cells as the game's looks do.
private func samplePlan() -> GroundLookStripPlan {
    let names = ["grass-0", "grass-1", "grass-2", "water-0", "water-1", "water-2"]
    let textures = Dictionary(uniqueKeysWithValues: names.enumerated().map { ($1, tileTexture(UInt64($0 + 1))) })
    let cells = [
        (0 ..< 3).map { (look: "grass-\($0)", base: "grass-0") },
        (0 ..< 3).map { (look: "water-\($0)", base: "water-\($0)") }
    ]
    return GroundLookStripPlan(key: "sample", cells: cells, textures: textures)
}

private func pixels(_ image: CGImage) throws -> [UInt8] {
    var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
    try bytes.withUnsafeMutableBytes { buffer in
        let context = try #require(CGContext(
            data: buffer.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    }
    return bytes
}

@Test("A look strip copies each image back only once")
func lookStripCopiesEachImageOnce() {
    let plan = samplePlan()
    var reads: [ObjectIdentifier: Int] = [:]
    _ = plan.draw { texture in
        reads[ObjectIdentifier(texture), default: 0] += 1
        return texture.cgImage()
    }
    #expect(reads.count == plan.textures.count)
    #expect(reads.values.allSatisfy { $0 == 1 }, "\(reads.values.sorted())")
}

@Test("A look strip has the pixels of one that copies its images again for every cell")
func lookStripKeepsItsPixels() throws {
    let plan = samplePlan()
    // Each cell drawn the plain way: the base image round it, the look in its middle.
    let context = try #require(CGContext(
        data: nil, width: 256 * 3, height: 128 * 2, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ))
    let offsets = [(-2, 0), (2, 0), (0, -2), (0, 2), (-1, -1), (1, -1), (-1, 1), (1, 1), (0, 0)]
    for (row, cells) in plan.cells.enumerated() {
        for (column, cell) in cells.enumerated() {
            context.saveGState()
            context.clip(to: CGRect(x: column * 256, y: row * 128, width: 256, height: 128))
            for (dx, dy) in offsets {
                let name = dx == 0 && dy == 0 ? cell.look : cell.base
                let image = try #require(plan.textures[name]).cgImage()
                context.draw(image, in: CGRect(x: column * 256 + 64 + dx * 64, y: row * 128 + 32 + dy * 32, width: 128, height: 64))
            }
            context.restoreGState()
        }
    }
    let expected = try #require(context.makeImage())
    let drawn = try #require(plan.draw { $0.cgImage() })
    #expect(drawn.width == expected.width && drawn.height == expected.height)
    #expect(try pixels(drawn) == pixels(expected))
}
