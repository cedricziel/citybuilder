import CityCore
import SwiftUI

/// Modal pause menu presented as a sheet over `CityRootView` when
/// `session.isPaused == true`. Spec: `add-game-pause-menu` /
/// `pause-menu` Requirement: Modal pause menu over the running game.
public struct PauseMenuView: View {
    @Bindable public var viewModel: PauseMenuViewModel
    private let statusClearAfter: TimeInterval

    public init(viewModel: PauseMenuViewModel, statusClearAfter: TimeInterval = 2.0) {
        self.viewModel = viewModel
        self.statusClearAfter = statusClearAfter
    }

    public var body: some View {
        VStack(spacing: 12) {
            Text(l10n: "pause.title")
                .font(.title2)
                .fontWeight(.semibold)
                .padding(.top, 24)

            VStack(spacing: 8) {
                ForEach(viewModel.actions) { action in
                    actionButton(action)
                }
            }
            .padding(.horizontal, 24)

            if let message = viewModel.statusMessage {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.bottom, 8)
                    .task(id: message) {
                        try? await Task.sleep(nanoseconds: UInt64(statusClearAfter * 1_000_000_000))
                        await MainActor.run {
                            if viewModel.statusMessage == message {
                                viewModel.clearStatus()
                            }
                        }
                    }
            }
            if let line = viewModel.session.autosaveLine() {
                Text(line)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("pause.autosaved")
            }
            Spacer(minLength: 0)
        }
        .frame(minWidth: 320, minHeight: 320)
        .padding(.vertical, 8)
        .confirmationDialog(GameText.string("pause.quitPrompt"), isPresented: $viewModel.isConfirmingQuit) {
            Button(GameText.string("pause.saveAndQuit")) { viewModel.confirmQuit(saving: true) }
            Button(GameText.string("pause.quitWithoutSaving"), role: .destructive) { viewModel.confirmQuit(saving: false) }
            Button(GameText.string("common.cancel"), role: .cancel) {}
        }
        // An alert, so that Stay shows on iPad too.
        .alert(GameText.string("pause.unsavedTitle"), isPresented: $viewModel.isConfirmingUnsavedQuit) {
            Button(GameText.string("pause.stay"), role: .cancel) {}
            Button(GameText.string("pause.quitAnyway"), role: .destructive) { viewModel.quitUnsaved() }
        } message: {
            Text(l10n: "pause.unsavedPrompt")
        }
    }

    @ViewBuilder
    private func actionButton(_ action: PauseMenuAction) -> some View {
        let button = Button {
            viewModel.invoke(action.kind)
        } label: {
            HStack(spacing: 10) {
                Image(systemName: action.systemImage)
                    .frame(width: 20)
                Text(action.label)
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(Color.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("pause.\(action.kind)")
        if action.kind == .resume {
            #if os(macOS)
            button.cancelActionHotkey()
            #else
            button.pauseHotkeys()
            #endif
        } else {
            button
        }
    }
}
