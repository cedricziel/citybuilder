import SwiftUI
import Testing
@testable import CityUI

@Suite("HUD bar shade")
struct HUDBarShadeTests {
    /// The Orders pill's glass over winter snow by day, measured in the Mac app: the palest background
    /// white HUD text sits on.
    private static let glassOverSnow = [130.0, 132, 135]

    private func contrastWithWhite(_ colour: [Double]) -> Double {
        let linear = colour.map { channel -> Double in
            let value = channel / 255
            return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 1.05 / (0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2] + 0.05)
    }

    @Test("white text on the bar over winter snow reaches 4.5 to 1")
    func whiteTextReadsOverSnow() {
        let shade = HUDBarShade.opacity(in: .dark)
        #expect(contrastWithWhite(Self.glassOverSnow.map { $0 * (1 - shade) }) >= 4.5)
        #expect(shade < 0.2, "the glass look stays")
    }

    @Test("the light appearance, with its dark text, keeps the glass as it was")
    func lightAppearanceIsNotShaded() {
        #expect(HUDBarShade.opacity(in: .light) == 0)
    }
}
