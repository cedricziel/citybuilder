import SwiftUI
import Testing
@testable import CityUI

@Suite("HUD bar shade")
struct HUDBarShadeTests {
    struct Setting: CustomTestStringConvertible {
        let scheme: ColorScheme
        let testDescription: String
        /// The bar's glass with nothing laid into it, over winter snow.
        let glass: [Double]
        /// The speed control's own glass inside the bar, where its labels sit.
        let speedGlass: [Double]
    }

    /// The glass by day and by night, as dark or darker (light appearance) and as pale or paler (dark
    /// appearance) than measured. Dark is the Mac app's. Light allows for iPhone and iPad, worked back from
    /// the 2.4 and 2.8 to 1 that #923 measured for the system's secondary grey.
    static let settings = [
        Setting(scheme: .dark, testDescription: "dark, day", glass: [130, 132, 135], speedGlass: [98, 98, 104]),
        Setting(scheme: .dark, testDescription: "dark, night", glass: [83, 89, 108], speedGlass: [75, 78, 90]),
        Setting(scheme: .light, testDescription: "light, day", glass: [170, 170, 174], speedGlass: [185, 188, 196]),
        Setting(scheme: .light, testDescription: "light, night", glass: [150, 152, 158], speedGlass: [170, 174, 190])
    ]

    private func luminance(_ colour: [Double]) -> Double {
        let linear = colour.map { channel -> Double in
            let value = channel / 255
            return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
    }

    private func contrast(_ first: [Double], _ second: [Double]) -> Double {
        let values = [luminance(first), luminance(second)].sorted()
        return (values[1] + 0.05) / (values[0] + 0.05)
    }

    private func shaded(_ colour: [Double], by shade: HUDBarShade) -> [Double] {
        colour.map { $0 * (1 - shade.opacity) + shade.white * 255 * shade.opacity }
    }

    private func textContrast(_ setting: Setting, _ increase: ColorSchemeContrast) -> Double {
        let text = Array(repeating: HUDBarText.white(in: setting.scheme) * 255, count: 3)
        return contrast(text, shaded(setting.glass, by: HUDBarShade.of(setting.scheme, increase)))
    }

    @Test("the date and captions reach 4.5 to 1 over snow", arguments: settings)
    func textReadsOverSnow(setting: Setting) {
        #expect(textContrast(setting, .standard) >= 4.5)
    }

    /// The unselected 2× and 3×: full strength's colour, let through by `opacity`.
    private func speedContrast(_ setting: Setting, opacity: Double) -> Double {
        let white = HUDBarText.white(in: setting.scheme) * 255
        return contrast(setting.speedGlass.map { white * opacity + $0 * (1 - opacity) }, setting.speedGlass)
    }

    @Test("an unselected speed reaches 4.5 to 1 and stays clearly weaker than the selected one", arguments: settings)
    func unselectedSpeedReads(setting: Setting) {
        let unselected = speedContrast(setting, opacity: HUDBarText.unselectedOpacity(in: setting.scheme))
        #expect(unselected >= 4.5)
        #expect(speedContrast(setting, opacity: 1) >= unselected * 1.25)
    }

    @Test("Increase Contrast visibly raises the contrast", arguments: settings)
    func increaseContrastRaisesIt(setting: Setting) {
        #expect(textContrast(setting, .increased) >= textContrast(setting, .standard) * 1.25)
    }

    @Test("the glass look stays without Increase Contrast")
    func standardBarStaysLight() {
        #expect(HUDBarShade.of(.light, .standard).opacity == 0)
        #expect(HUDBarShade.of(.dark, .standard).opacity < 0.2)
    }

    @Test("the white status line reads over snow in the dark appearance")
    func statusLineReadsOverSnow() {
        let snow = [244.0, 243, 243]
        let shade = StatusLineShade.opacity(in: .dark)
        #expect(contrast([255, 255, 255], snow.map { $0 * (1 - shade) }) >= 4.5)
        #expect(StatusLineShade.opacity(in: .light) == 0, "its clock is dark there, and reads")
    }
}
