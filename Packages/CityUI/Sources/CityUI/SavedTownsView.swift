import SwiftUI

/// The Your Towns sheet: a tap opens the town. Spec: `safe-town-saves`
/// (`saved-towns`).
struct SavedTownsView: View {
    let model: SavedTownsModel
    let onClose: () -> Void

    var body: some View {
        NavigationStack {
            List(model.sections) { section in
                SwiftUI.Section(section.title) {
                    ForEach(section.towns) { town in
                        Button {
                            model.open(town)
                        } label: {
                            row(town)
                        }
                        #if !os(tvOS)
                        .buttonStyle(TownRowButtonStyle())
                        #endif
                        .disabled(!town.canOpen)
                        .accessibilityIdentifier("towns.row")
                    }
                }
            }
            .navigationTitle(GameText.string("title.yourTowns"))
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(GameText.string("common.close"), action: onClose).cancelActionHotkey()
                }
            }
        }
        .task { await model.loadDetails() }
        .alert(
            SaveLoadFailure.title,
            isPresented: Binding(
                get: { model.openFailure != nil },
                set: { if !$0 { model.dismissOpenFailure() } }
            )
        ) {
            Button(GameText.string("common.ok"), role: .cancel) {}
        } message: {
            Text(l10n: "title.loadFailed")
        }
        #if os(macOS)
        // A Mac sheet sizes to its content; give the list room.
        .frame(minWidth: 460, minHeight: 420)
        #endif
        .tvSheetWidth()
    }

    private func row(_ town: SavedTownsModel.Town) -> some View {
        HStack(spacing: 14) {
            picture(town)
                .frame(width: 56, height: 56)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(model.title(of: town)).font(.headline)
                    if let result = model.result(of: town) { badge(result) }
                }
                if let subtitle = model.subtitle(of: town) {
                    Text(subtitle).font(.subheadline).foregroundStyle(Self.accent)
                }
                if let line = model.detailLine(of: town) { detail(line) }
                if let warning = SavedTownsModel.warning(for: town) {
                    Label(warning, systemImage: "exclamationmark.triangle.fill")
                        .font(.subheadline)
                        .foregroundStyle(Self.accent)
                } else {
                    detail(SavedTownsModel.playedText(town.save.writeDate))
                }
            }
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private static let accent = Color(red: 0.62, green: 0.36, blue: 0.16)

    @ViewBuilder
    private func badge(_ result: TownDetails.Outcome) -> some View {
        if result == .won {
            Label(GameText.string("towns.won"), systemImage: "checkmark.circle.fill")
                .font(.subheadline.bold())
                .foregroundStyle(.green)
        } else {
            Text(l10n: "towns.lost").font(.subheadline.bold()).foregroundStyle(.secondary)
        }
    }

    private func detail(_ text: String) -> some View {
        Text(text).font(.subheadline).foregroundStyle(.secondary)
    }

    @ViewBuilder
    private func picture(_ town: SavedTownsModel.Town) -> some View {
        if let details = town.details {
            BuildingIconLoader.image(for: SavedTownsModel.picture(for: details.age))
                .resizable()
                .scaledToFit()
                .opacity(town.canOpen ? 1 : 0.4)
        } else if town.reading == nil {
            ProgressView()
        } else {
            Color.clear
        }
    }
}

#if !os(tvOS)
/// A list row that isn't tinted, and stays readable while disabled: the
/// system styles fade the warning on a town that can't be opened.
private struct TownRowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.6 : 1)
    }
}
#endif
