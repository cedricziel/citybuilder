import SwiftUI
import Testing
@testable import CityUI

/// Where both lie, the colour of the middle: red for the placement controls, blue for the HUD.
@MainActor
private func middle(of view: some View) throws -> [UInt8] {
    let image = try #require(ImageRenderer(content: view.frame(width: 3, height: 3)).cgImage)
    var pixel = [UInt8](repeating: 0, count: 4)
    let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
    try pixel.withUnsafeMutableBytes { buffer in
        let context = try #require(CGContext(
            data: buffer.baseAddress, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.draw(image, in: CGRect(x: -image.width / 2, y: -image.height / 2, width: image.width, height: image.height))
    }
    return pixel
}

/// The drawer and the banners are the HUD's, so they cover the arrows, check and cross (#786).
@MainActor
@Test("the HUD's panels lie over the placement controls")
func hudLiesOverPlacementControls() throws {
    let controls = Color(.sRGB, red: 1, green: 0, blue: 0)
    let layers = Color(.sRGB, red: 0, green: 0, blue: 1).coveringMapControls(controls)

    let pixel = try middle(of: layers)

    #expect(pixel[0] < 10)
    #expect(pixel[2] > 245)
}
