import SwiftUI

/// Apple TV's "House built · $50, hold to undo" above the tool strip,
/// with a ring that fills while select is held. Nothing in it takes focus.
/// Spec: `tv-remote-controls` / Hold select undoes the last placement.
struct UndoHoldLabel: View {
    let remote: TVRemoteController

    var body: some View {
        if let offer = remote.undoHoldOffer {
            UndoHoldCapsule(offer: offer, isHolding: remote.isHoldingForUndo)
                .measuringHUDPanel()
                .panelTransition(.rise)
        }
    }
}

/// The label's face. Its fonts are Apple TV's text styles; a test on the Mac passes their sizes.
struct UndoHoldCapsule: View {
    let offer: UndoPill
    let isHolding: Bool
    var titleFont: Font = .headline
    var hintFont: Font = .subheadline

    var body: some View {
        HStack(spacing: 16) {
            if !offer.isWaiting { ring }
            Text(offer.title)
                .font(titleFont)
            if !offer.isWaiting {
                Text(l10n: "undo.holdHint")
                    .font(hintFont)
                    .foregroundStyle(.secondary)
            }
        }
        .lineLimit(1)
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .background(.thinMaterial, in: Capsule())
        .hudChromeTypeSize()
        .accessibilityElement(children: .combine)
    }

    /// The remote's select button, ringed by the time left to hold it.
    private var ring: some View {
        ZStack {
            Circle().stroke(.tertiary, lineWidth: 5)
            Circle()
                .trim(from: 0, to: isHolding ? 1 : 0)
                .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(
                    isHolding ? .linear(duration: RemoteInputMapper.undoHoldDuration) : nil, value: isHolding
                )
            Circle().fill(.primary).padding(11)
        }
        .frame(width: 40, height: 40)
        .accessibilityHidden(true)
    }
}
