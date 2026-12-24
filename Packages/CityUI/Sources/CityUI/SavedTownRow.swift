import SwiftUI

/// What one row of Your Towns says.
struct SavedTownRowContent {
    var title: String
    var subtitle: String?
    /// "Won" or "Lost", for a finished campaign or scenario town.
    var result: (text: String, isWon: Bool)?
    var detail: String?
    var played: String?
    /// Why the town can't be opened; shown in place of `played`.
    var warning: String?
}

/// The picture and the words of one row.
struct SavedTownRow<Picture: View>: View {
    let content: SavedTownRowContent
    @ViewBuilder var picture: Picture

    var body: some View {
        HStack(spacing: 14) {
            picture
                .frame(width: 56, height: 56)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    // A long name wraps; neither it nor the badge is cut off.
                    Text(content.title).font(.headline).fixedSize(horizontal: false, vertical: true)
                    if let result = content.result { badge(result).fixedSize() }
                }
                if let subtitle = content.subtitle {
                    Text(subtitle).font(.subheadline).foregroundStyle(accent)
                }
                if let line = content.detail { detail(line) }
                if let warning = content.warning {
                    Label(warning, systemImage: "exclamationmark.triangle.fill")
                        .font(.subheadline)
                        .foregroundStyle(accent)
                } else if let played = content.played {
                    detail(played)
                }
            }
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var accent: Color {
        Color(red: 0.62, green: 0.36, blue: 0.16)
    }

    @ViewBuilder
    private func badge(_ result: (text: String, isWon: Bool)) -> some View {
        if result.isWon {
            Label(result.text, systemImage: "checkmark.circle.fill")
                .font(.subheadline.bold())
                .foregroundStyle(.green)
        } else {
            Text(result.text).font(.subheadline.bold()).foregroundStyle(.secondary)
        }
    }

    private func detail(_ text: String) -> some View {
        Text(text).font(.subheadline).foregroundStyle(.secondary)
    }
}
