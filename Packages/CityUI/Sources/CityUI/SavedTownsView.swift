import SwiftUI

/// The Your Towns sheet: a tap opens the town. Spec: `safe-town-saves`
/// (release slice, A6).
struct SavedTownsView: View {
    let model: SavedTownsModel
    let onClose: () -> Void

    var body: some View {
        NavigationStack {
            List(model.towns) { town in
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
            picture(town.state)
                .frame(width: 56, height: 56)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                switch town.state {
                case let .ready(details):
                    Text(model.heading(of: details)).font(.headline)
                    detail(model.summaryLine(of: details))
                    detail(SavedTownsModel.playedText(town.save.writeDate))
                case .loading:
                    Text(town.save.displayName).font(.headline)
                    detail(SavedTownsModel.playedText(town.save.writeDate))
                case .unreadable:
                    Text(town.save.displayName).font(.headline)
                    Label(GameText.string("title.townUnreadable"), systemImage: "exclamationmark.triangle.fill")
                        .font(.subheadline)
                        .foregroundStyle(Color(red: 0.62, green: 0.36, blue: 0.16))
                }
            }
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private func detail(_ text: String) -> some View {
        Text(text).font(.subheadline).foregroundStyle(.secondary)
    }

    @ViewBuilder
    private func picture(_ state: SavedTownsModel.RowState) -> some View {
        switch state {
        case let .ready(details):
            BuildingIconLoader.image(for: SavedTownsModel.picture(for: details.age))
                .resizable()
                .scaledToFit()
        case .loading:
            ProgressView()
        case .unreadable:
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
