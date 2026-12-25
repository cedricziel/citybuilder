import SwiftUI

/// The paper the panels that describe the town are drawn on: the inspector
/// callout, the build drawer, the Statistics sheet and the banners. Spec:
/// `platform-shells` / Parchment panels.
enum Parchment {
    static let paperHex: UInt32 = 0xEDDDB3
    static let edgeHex: UInt32 = 0x6B4A29
    static let inkHex: UInt32 = 0x3D2914

    static let paper = Color(rgb: paperHex)
    static let edge = Color(rgb: edgeHex)
    static let ink = Color(rgb: inkHex)
    /// A second line under a row's name.
    static let soft = Color(rgb: 0x5D452A)
    /// A tile, chip or button raised from the page.
    static let raised = Color(rgb: 0xF7ECD0)
    /// A tile or chip sunk into the page.
    static let sunk = edge.opacity(0.12)
    static let alert = Color(rgb: 0x8A2A1A)
    static let onAlert = Color(rgb: 0xFBEEDD)
    static let short = Color(rgb: 0xE9B67A)
    static let onShort = Color(rgb: 0x5C2A00)
    /// Something waits and will go on by itself: amber, where `alert` stops the player.
    static let waits = Color(rgb: 0xF2C063)
    static let onWaits = Color(rgb: 0x2A1700)
    /// The short count of a building that will wait, on the placement bar.
    static let waitsInk = Color(rgb: 0x7A4300)
    static let meter = Color(rgb: 0x5C7A2E)
    /// What waits for a good.
    static let waiting = Color(rgb: 0xF2C063)
    static let onWaiting = Color(rgb: 0x2A1700)
    static let edgeWidth: CGFloat = 2

    static func title(_ style: Font.TextStyle = .headline) -> Font {
        .system(style, design: .serif).weight(.bold)
    }
}

extension Color {
    /// A colour from 0xRRGGBB.
    init(rgb: UInt32) {
        self.init(
            red: Double((rgb >> 16) & 0xFF) / 255,
            green: Double((rgb >> 8) & 0xFF) / 255,
            blue: Double(rgb & 0xFF) / 255
        )
    }

    /// Amber words that ask for attention, lifted for a dark material.
    static func amberText(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.96, green: 0.65, blue: 0.29) : Color(hex: "#552E00")
    }
}

/// The disc behind a building tile's corner badge, dark red for a missing good.
struct TileBadgeDisc: ViewModifier {
    var isMissing = false

    func body(content: Content) -> some View {
        content
            .padding(3)
            .background(isMissing ? Parchment.alert : Parchment.raised, in: Circle())
            .overlay(Circle().strokeBorder(isMissing ? .clear : Parchment.edge, lineWidth: 1))
            .padding(3)
    }
}

extension View {
    /// A building's tile on the paper: sunk, or raised with a red edge once armed.
    func parchmentTile(isArmed: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        return background(isArmed ? Parchment.raised : Parchment.sunk, in: shape)
            .overlay {
                shape.strokeBorder(isArmed ? Parchment.alert : Parchment.edge.opacity(0.25), lineWidth: isArmed ? 2 : 1)
            }
    }

    /// Paper, edge and ink, in the light appearance whatever the system's,
    /// so `.secondary` text stays a lighter ink on the paper.
    func parchmentPanel(cornerRadius: CGFloat = 10) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return foregroundStyle(Parchment.ink)
            .tint(Parchment.edge)
            .environment(\.colorScheme, .light)
            // On the paper alone: on the whole panel the shadow would fall
            // from everything written on it too, and blur it.
            .background(shape.fill(Parchment.paper).shadow(color: .black.opacity(0.3), radius: 9, y: 4))
            .overlay(shape.strokeBorder(Parchment.edge, lineWidth: Parchment.edgeWidth))
    }
}
