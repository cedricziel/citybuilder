import SwiftUI

/// The Your Towns sheet: a tap opens the town, its menu renames or deletes it. Spec:
/// `safe-town-saves` (`saved-towns`).
struct SavedTownsView: View {
    @Bindable var model: SavedTownsModel
    let onClose: () -> Void
    @AccessibilityFocusState private var focusedRow: UUID?

    var body: some View {
        NavigationStack {
            List(model.sections) { section in
                SwiftUI.Section(section.title) {
                    ForEach(section.towns) { town in
                        entry(town)
                    }
                }
            }
            .onChange(of: model.focusedTown) { _, town in focusedRow = town }
            // Return and Escape both keep the town: nothing destructive is the default.
            .alert(GameText.string("towns.delete.title", model.deleteName), isPresented: $model.isConfirmingDelete) {
                Button(GameText.string("towns.delete.action"), role: .destructive) { model.commitDelete() }
                Button(GameText.string("towns.delete.keep"), role: .cancel) {}
                    .defaultActionHotkey()
            } message: {
                Text(l10n: "towns.delete.message")
            }
            .escapeDismisses($model.isConfirmingDelete)
            .navigationDestination(isPresented: Binding(
                get: { model.earlierPage != nil },
                set: { if !$0 { model.earlierPage = nil } }
            )) {
                EarlierSavesView(model: model, onClose: onClose)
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
        .onReceive(NotificationCenter.default.publisher(for: NameFieldLimit.changed)) { change in
            if model.isRenaming { NameFieldLimit.apply(to: change.object) }
        }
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
        .alert(GameText.string("towns.delete.failed", model.deleteName), isPresented: $model.deleteFailed) {
            Button(GameText.string("common.ok"), role: .cancel) {}
        } message: {
            Text(l10n: "towns.delete.failedMessage")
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
        VStack(alignment: .leading, spacing: 0) {
            titleRow(town)
            if model.offersEarlierLink(town) {
                Button {
                    model.showEarlier(town)
                } label: {
                    HStack(spacing: 4) {
                        Text(l10n: "towns.earlier.link")
                        Image(systemName: "chevron.forward").font(.caption)
                    }
                    .font(.subheadline)
                    .frame(minHeight: 44)
                }
                .buttonStyle(.borderless)
                // Under the words, past the picture.
                .padding(.leading, 70)
                .accessibilityIdentifier("towns.earlierLink")
            }
        }
        #endif
    }

    #if !os(tvOS)
    private func titleRow(_ town: SavedTownsModel.Town) -> some View {
        // The menu's own 44 points hold its distance from the words.
        HStack(spacing: 0) {
            openButton(town)
                .buttonStyle(TownRowButtonStyle())
                .disabled(!town.canOpen)
            if model.canDelete(town) {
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
                // Into the row's inset, so that the words keep the width.
                .padding(.trailing, -12)
                .accessibilityLabel(GameText.string("towns.menu", model.title(of: town)))
                .accessibilityIdentifier("towns.menu")
            }
        }
    }
    #endif

    private func openButton(_ town: SavedTownsModel.Town) -> some View {
        Button {
            model.open(town)
        } label: {
            row(town)
        }
        .accessibilityIdentifier("towns.row")
        .accessibilityFocused($focusedRow, equals: town.id)
    }

    @ViewBuilder
    private func actions(_ town: SavedTownsModel.Town) -> some View {
        // Apple TV lists them from M8, when what is kept there is settled.
        #if !os(tvOS)
        if model.canShowEarlier(town) {
            Button {
                model.showEarlier(town)
            } label: {
                Label(GameText.string("towns.earlier.menu"), systemImage: "clock.arrow.circlepath")
            }
        }
        #endif
        if model.canRename(town) {
            Button {
                model.startRename(town)
            } label: {
                Label(GameText.string("towns.rename.menu"), systemImage: "pencil")
            }
        }
        // Not on Apple TV yet: there the save would come back from iCloud.
        #if !os(tvOS)
        if model.canDelete(town) {
            Button(role: .destructive) {
                model.startDelete(town)
            } label: {
                Label(GameText.string("towns.delete.menu"), systemImage: "trash")
            }
        }
        #endif
    }

    private func row(_ town: SavedTownsModel.Town) -> some View {
        SavedTownRow(content: content(of: town)) { picture(town) }
    }

    private func content(of town: SavedTownsModel.Town) -> SavedTownRowContent {
        SavedTownRowContent(
            title: model.title(of: town),
            subtitle: model.subtitle(of: town),
            result: model.result(of: town).map { result in
                (GameText.string(result == .won ? "towns.won" : "towns.lost"), result == .won)
            },
            detail: model.detailLine(of: town).map(SavedTownsModel.unbroken),
            played: SavedTownsModel.playedText(town.save.writeDate),
            warning: SavedTownsModel.warning(for: town)
        )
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
