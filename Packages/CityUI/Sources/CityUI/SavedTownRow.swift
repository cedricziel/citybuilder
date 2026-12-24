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
                heading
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
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    /// The result sits beside the name while both fit on one line, else
    /// below it. Neither is cut off, and the result is never broken.
    @ViewBuilder
    private var heading: some View {
        if let result = content.result {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    name.lineLimit(1)
                    badge(result)
                }
                VStack(alignment: .leading, spacing: 2) {
                    name.fixedSize(horizontal: false, vertical: true)
                    badge(result)
                }
            }
        } else {
            name.fixedSize(horizontal: false, vertical: true)
        }
    }

    private var name: some View {
        Text(content.title).font(.headline)
    }

    private var accent: Color {
        Color(red: 0.62, green: 0.36, blue: 0.16)
    }

    /// Not a `Label`: in a list row that takes the list's label style, which
    /// lost the word and made the row several times as tall.
    private func badge(_ result: (text: String, isWon: Bool)) -> some View {
        HStack(spacing: 4) {
            if result.isWon { Image(systemName: "checkmark.circle.fill") }
            Text(result.text)
        }
        .font(.subheadline.bold())
        .foregroundStyle(result.isWon ? AnyShapeStyle(Color.green) : AnyShapeStyle(HierarchicalShapeStyle.secondary))
        .lineLimit(1)
        .fixedSize()
    }

    private func detail(_ text: String) -> some View {
        Text(text).font(.subheadline).foregroundStyle(.secondary)
    }
}
