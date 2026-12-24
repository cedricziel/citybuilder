import SwiftUI

/// The pill's text sizes. Tests on the Mac pass the iPhone's.
struct UndoPillFonts {
    var title = Font.subheadline.weight(.semibold)
    var action = Font.footnote.weight(.semibold)
}

/// How much of the pill's text there is room for.
enum UndoPillTier {
    case full, short, compact
}

struct UndoPillContent: View {
    let pill: UndoPill
    let tier: UndoPillTier
    let fonts: UndoPillFonts
    let undo: () -> Void

    var body: some View {
        switch tier {
        case .full: titled(pill.title)
        case .short: titled(pill.shortTitle)
        case .compact: compact
        }
    }

    /// VoiceOver reads the full title, however much of it shows.
    private func titled(_ title: String) -> some View {
        HStack(spacing: 4) {
            Text(title)
                .font(fonts.title)
                .hudOneLine()
                .accessibilityLabel(pill.title)
            if !pill.isWaiting {
                button {
                    Text(l10n: "undo.action")
                        .hudOneLine()
                        .padding(.horizontal, 12)
                        .frame(minWidth: 44, minHeight: 44)
                }
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, pill.isWaiting ? 16 : 4)
        .frame(minHeight: 48)
    }

    /// The arrow and "Undo" alone; a waiting pill has no button to shrink to.
    @ViewBuilder
    private var compact: some View {
        if pill.isWaiting {
            titled(pill.shortTitle)
        } else {
            button {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.uturn.backward")
                    Text(l10n: "undo.action").hudOneLine()
                }
                .padding(.horizontal, 16)
                .frame(minWidth: 48, minHeight: 48)
            }
            .accessibilityValue(pill.title)
        }
    }

    private func button(@ViewBuilder label: () -> some View) -> some View {
        Button(action: undo) {
            label()
                .font(fonts.action)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(Color.accentColor)
    }
}

/// "House built · $50 [Undo]" above the iPhone's tray, or as much of it as
/// there is room for. Spec: `platform-shells` / Undo after placing.
struct UndoPillView: View {
    /// The room the tool strip leaves for the pill in an iPhone's landscape row.
    static let reservedWidth: CGFloat = 150

    /// What the tool strip keeps beside the pill, enough for its hint on two lines.
    static let stripWidth: CGFloat = 220

    let session: GameSession
    var fonts = UndoPillFonts()

    var body: some View {
        if let pill = session.visibleUndoPill {
            ViewThatFits(in: .horizontal) {
                content(pill, .full)
                content(pill, .short)
                // The last one shows whatever the room, so it keeps its width.
                content(pill, .compact).fixedSize(horizontal: true, vertical: false)
            }
            .background(.thinMaterial, in: Capsule())
            .hudChromeTypeSize()
            .measuringHUDPanel()
            .panelTransition(.rise)
            // Sized before the tool strip, which would otherwise split the row with it.
            .layoutPriority(1)
        }
    }

    private func content(_ pill: UndoPill, _ tier: UndoPillTier) -> UndoPillContent {
        UndoPillContent(pill: pill, tier: tier, fonts: fonts, undo: session.undoLastPlacement)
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
