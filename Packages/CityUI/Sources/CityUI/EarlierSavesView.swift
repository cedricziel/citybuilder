import SwiftUI

/// The page of one town's earlier saves, pushed inside Your Towns.
struct EarlierSavesView: View {
    @Bindable var model: SavedTownsModel
    let onClose: () -> Void

    var body: some View {
        content
            .navigationTitle(GameText.string("towns.earlier.title"))
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(GameText.string("common.close"), action: onClose).cancelActionHotkey()
                }
            }
            .task { await model.loadEarlier() }
            .alert(GameText.string("towns.earlier.confirmTitle"), isPresented: $model.isConfirmingEarlier) {
                Button(GameText.string("towns.earlier.open")) {
                    Task { await model.openChosen() }
                }
                .defaultActionHotkey()
                Button(GameText.string("common.cancel"), role: .cancel) {}
            } message: {
                Text(model.confirmationMessage)
            }
            .alert(GameText.string("towns.earlier.failed"), isPresented: $model.earlierFailed) {
                Button(GameText.string("common.ok"), role: .cancel) {}
            }
    }

    @ViewBuilder
    private var content: some View {
        if let page = model.earlierPage, let history = page.history {
            if page.rows.isEmpty {
                VStack(spacing: 0) {
                    Text(page.townName).font(.subheadline).foregroundStyle(.secondary)
                    ContentUnavailableView(
                        GameText.string("towns.earlier.none"),
                        systemImage: "clock.arrow.circlepath",
                        description: Text(l10n: "towns.earlier.noneHint")
                    )
                }
            } else {
                List {
                    SwiftUI.Section {
                        if let now = history.now {
                            row(now)
                                .opacity(0.55)
                                .accessibilityElement(children: .combine)
                                .accessibilityValue(GameText.string("towns.earlier.nowValue"))
                        }
                        ForEach(page.rows, id: \.file) { save in
                            Button {
                                model.choose(save)
                            } label: {
                                row(save)
                            }
                            .foregroundStyle(.primary)
                            .accessibilityIdentifier("towns.earlierSave")
                        }
                    } header: {
                        Text(GameText.string(
                            page.isDamaged ? "towns.earlier.introDamaged" : "towns.earlier.intro", page.townName
                        ))
                        .textCase(nil)
                    }
                }
            }
        } else {
            ProgressView()
        }
    }

    /// "Checkpoint", "Summer 1206 · 171 residents" and the time.
    private func row(_ save: TownSave) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(l10n: Self.name(of: save.kind)).font(.headline)
                Text(SavedTownsModel.unbroken(
                    "\(GameText.date(save.date)) · \(GameText.string("count.resident", save.residents))"
                ))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(SavedTownsModel.rowTime(save.writtenAt))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.trailing)
        }
        .contentShape(Rectangle())
    }

    private static func name(of kind: TownSave.Kind) -> String {
        switch kind {
        case .now: "towns.earlier.now"
        case .previous: "towns.earlier.previous"
        case .checkpoint: "towns.earlier.checkpoint"
        case .sessionStart: "towns.earlier.sessionStart"
        }
    }
}
