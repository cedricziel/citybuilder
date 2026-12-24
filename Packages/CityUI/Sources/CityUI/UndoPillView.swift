import SwiftUI

/// "House built · $50 [Undo]" above the iPhone's tray. Spec: `platform-shells` /
/// Undo after placing.
struct UndoPillView: View {
    /// The room the tool strip leaves for the pill in an iPhone's landscape row.
    static let reservedWidth: CGFloat = 150

    let session: GameSession

    var body: some View {
        if let pill = session.visibleUndoPill {
            HStack(spacing: 4) {
                Text(pill.title)
                    .font(.subheadline.weight(.semibold))
                    .hudOneLine()
                if !pill.isWaiting {
                    Button(action: session.undoLastPlacement) {
                        Text(l10n: "undo.action")
                            .font(.footnote.weight(.semibold))
                            .hudOneLine()
                            .padding(.horizontal, 12)
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Color.accentColor)
                }
            }
            .padding(.leading, 16)
            .padding(.trailing, pill.isWaiting ? 16 : 4)
            .frame(minHeight: 48)
            .background(.thinMaterial, in: Capsule())
            .hudChromeTypeSize()
            .measuringHUDPanel()
            .panelTransition(.rise)
        }
    }
}

extension View {
    /// Hands the Mac window's undo manager to the game while it shows.
    @ViewBuilder
    func bindsUndo(to session: GameSession) -> some View {
        #if os(macOS)
        modifier(UndoManagerBinding(session: session))
        #else
        self
        #endif
    }
}

#if os(macOS)
private struct UndoManagerBinding: ViewModifier {
    let session: GameSession
    @Environment(\.undoManager) private var manager

    func body(content: Content) -> some View {
        content
            .onChange(of: manager, initial: true) { session.bindUndo(manager) }
            .onDisappear { session.bindUndo(nil) }
    }
}
#endif
