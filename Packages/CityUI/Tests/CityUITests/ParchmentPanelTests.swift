import CoreGraphics
import SwiftUI
import Testing
@testable import CityUI

/// A parchment panel casts a shadow; what is written on it casts none, which
/// would blur it.
@MainActor
struct ParchmentPanelTests {
    /// A 40-point block of ink in the middle of a 120-point panel, which has
    /// 20 points of white around it.
    private func render() throws -> CGImage {
        let panel = Rectangle()
            .fill(Parchment.ink)
            .frame(width: 40, height: 40)
            .padding(40)
            .parchmentPanel()
            .padding(20)
            .background(Color.white)
        return try #require(ImageRenderer(content: panel).cgImage)
    }

    /// The brightness of the pixel `x`, `y` from the top left, 0 to 765.
    private func brightness(_ image: CGImage, _ x: Int, _ y: Int) throws -> Int {
        var pixels = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        try pixels.withUnsafeMutableBytes { buffer in
            let context = try #require(CGContext(
                data: buffer.baseAddress, width: image.width, height: image.height,
                bitsPerComponent: 8, bytesPerRow: image.width * 4, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ))
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        }
        let start = (y * image.width + x) * 4
        return pixels[start ..< start + 3].reduce(0) { $0 + Int($1) }
    }

    @Test func whatIsOnThePaperCastsNoShadow() throws {
        let image = try render()
        let paper = try brightness(image, 40, 80)
        // Just under the block, where its shadow would fall.
        #expect(try abs(brightness(image, 80, 105) - paper) <= 2)
    }

    @Test func thePanelStillCastsItsShadow() throws {
        let image = try render()
        // Just under the panel, on the white.
        #expect(try brightness(image, 80, 144) < 740)
    }
}
