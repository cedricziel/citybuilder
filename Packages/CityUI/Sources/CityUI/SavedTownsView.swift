import SwiftUI

/// The Your Towns sheet: a tap opens the town, its menu renames it. Spec:
/// `safe-town-saves` (`saved-towns`).
struct SavedTownsView: View {
    @Bindable var model: SavedTownsModel
    let onClose: () -> Void

    var body: some View {
        NavigationStack {
            List(model.sections) { section in
                SwiftUI.Section(section.title) {
                    ForEach(section.towns) { town in
                        entry(town)
                    }
                }
            }
            .navigationTitle(GameText.string("title.yourTowns"))
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(GameText.string("common.close"), action: onClose).cancelActionHotkey()
                }
            }
            .alert(GameText.string("towns.rename.title"), isPresented: $model.isRenaming) {
                TextField(model.originalName, text: $model.draft)
                Button(GameText.string("common.cancel"), role: .cancel) {}
                Button(GameText.string("towns.rename.action")) { model.commitRename() }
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
        .alert(GameText.string("towns.rename.failed"), isPresented: $model.renameFailed) {
            Button(GameText.string("common.ok"), role: .cancel) {}
        }
        #if os(macOS)
        // A Mac sheet sizes to its content; give the list room.
        .frame(minWidth: 460, minHeight: 420)
        #endif
        .tvSheetWidth()
    }

    /// The row and, beside it, its menu. Apple TV has no room to focus a
    /// second button in a row, so there a long press shows the menu.
    @ViewBuilder
    private func entry(_ town: SavedTownsModel.Town) -> some View {
        #if os(tvOS)
        // A disabled button can't be focused, and so could not be renamed.
        openButton(town)
            .disabled(!town.canOpen && !model.canRename(town))
            .contextMenu { actions(town) }
        #else
        HStack(spacing: 8) {
            openButton(town)
                .buttonStyle(TownRowButtonStyle())
                .disabled(!town.canOpen)
            if model.canRename(town) {
                Menu {
                    actions(town)
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.title3)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .menuStyle(.button)
                .buttonStyle(.borderless)
                .menuIndicator(.hidden)
                .fixedSize()
                .accessibilityLabel(GameText.string("towns.menu", model.title(of: town)))
                .accessibilityIdentifier("towns.menu")
            }
        }
        #endif
    }

    private func openButton(_ town: SavedTownsModel.Town) -> some View {
        Button {
            model.open(town)
        } label: {
            row(town)
        }
        .accessibilityIdentifier("towns.row")
    }

    @ViewBuilder
    private func actions(_ town: SavedTownsModel.Town) -> some View {
        if model.canRename(town) {
            Button {
                model.startRename(town)
            } label: {
                Label(GameText.string("towns.rename.menu"), systemImage: "pencil")
            }
        }
    }

    private func row(_ town: SavedTownsModel.Town) -> some View {
        HStack(spacing: 14) {
            picture(town)
                .frame(width: 56, height: 56)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    // A long name wraps; neither it nor the badge is cut off.
                    Text(model.title(of: town)).font(.headline).fixedSize(horizontal: false, vertical: true)
                    if let result = model.result(of: town) { badge(result).fixedSize() }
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
