import CityCore
import SwiftUI

/// The seasonal event warned or under way, as the HUD names it. Spec:
/// `platform-shells` / Seasonal events show banners and a chip.
public struct EventChip: Equatable, Sendable {
    public let event: SeasonalEvent
    public let season: Season
    /// Buildings on fire while the event is under way; nil while it is only warned.
    public let burning: Int?

    public init(_ onset: SeasonalEventOnset, burning: Int? = nil) {
        event = onset.event
        season = onset.season
        self.burning = burning
    }

    /// "Fire risk · Summer" while warned, "Fire · 2 burning" or "Fire season ·
    /// Summer" once under way, "Blight · Summer", "Festival · by Autumn".
    public var text: String {
        let season = GameText.string(season.nameKey)
        return switch event.effect {
        case .fire:
            switch burning {
            case nil: GameText.string("chip.fireRisk", season)
            case 0?: GameText.string("chip.fireSeason", season)
            case let count?: GameText.string("chip.fireBurning", count)
            }
        case .blight: GameText.string("chip.blight", season)
        case .fever: GameText.string("chip.fever", season)
        case .festival: GameText.string("chip.festival", season)
        }
    }

    var symbol: String {
        switch event.effect {
        case .fire: "flame.fill"
        case .blight: "leaf.fill"
        case .fever: "thermometer.medium"
        case .festival: "party.popper.fill"
        }
    }
}

/// Where the chip fits: in the HUD's left column, beside the first-steps
/// card when it shows. Where the column is too narrow for the words in the
/// player's language, only the glyph shows, so the text never truncates.
enum EventChipLayout {
    /// The smallest side of the chip's tap target.
    static let minimumTapSide: CGFloat = 44

    static let chipHeight: CGFloat = 26

    /// On Apple TV tall enough for its focus highlight.
    static func height(layout: HUDLayout) -> CGFloat {
        layout.focusableHeight(chipHeight)
    }

    /// How far the chip's tap target reaches past it above and below, so it is
    /// `minimumTapSide` tall without making the column's row taller.
    static func tapOutset(layout: HUDLayout) -> CGFloat {
        max(0, (minimumTapSide - height(layout: layout)) / 2)
    }
}

/// The amber glass chip of the approved canvas (Warning, option B). Tapping
/// it shows the warning again; on Apple TV it is a focusable plain button,
/// which lifts when focused like the other HUD buttons.
struct EventChipView: View {
    let chip: EventChip?
    let layout: HUDLayout
    let onTap: () -> Void

    var body: some View {
        if let chip {
            Button(action: onTap) {
                EventChipLabel(chip: chip, layout: layout)
            }
            .buttonStyle(.plain)
            .hudChromeTypeSize()
            .accessibilityLabel(GameText.string("a11y.eventChip", chip.text))
            .frame(maxWidth: .infinity, alignment: .leading)
            .transition(.opacity)
        }
    }
}

/// The chip's capsule: the words where the column holds them in the
/// player's language, else the glyph alone.
struct EventChipLabel: View {
    let chip: EventChip
    let layout: HUDLayout
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        // Each variant sets its own tap shape: one around the outer view would cut the
        // target back to the row.
        ViewThatFits(in: .horizontal) {
            tappable(capsule(showsText: true))
            // The glyph alone is narrower than a target too.
            tappable(capsule(showsText: false).frame(minWidth: EventChipLayout.minimumTapSide))
        }
    }

    /// The chip is too low to tap: its target grows to 44 points, reaching past the row
    /// above and below rather than making it taller.
    private func tappable(_ chip: some View) -> some View {
        chip
            .padding(.vertical, EventChipLayout.tapOutset(layout: layout))
            .contentShape(Rectangle())
            .padding(.vertical, -EventChipLayout.tapOutset(layout: layout))
    }

    private func capsule(showsText: Bool) -> some View {
        HStack(spacing: 6) {
            Image(systemName: chip.symbol)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 18, height: 18)
                .background(Color(red: 0.91, green: 0.51, blue: 0.05), in: Circle())
                .accessibilityHidden(true)
            if showsText {
                Text(chip.text)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                    .fixedSize()
            }
        }
        .foregroundStyle(amber)
        .padding(.leading, 4)
        .padding(.trailing, 10)
        .frame(height: EventChipLayout.height(layout: layout))
        .background(.thinMaterial, in: Capsule())
        .overlay(Capsule().stroke(Color.black.opacity(0.08), lineWidth: 1))
    }

    /// The canvas's #8a4b00, lifted for a dark material.
    private var amber: Color {
        colorScheme == .dark ? Color(red: 0.96, green: 0.65, blue: 0.29) : Color(red: 0.54, green: 0.29, blue: 0)
    }
}
