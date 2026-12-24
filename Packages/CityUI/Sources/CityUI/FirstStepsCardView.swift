import SwiftUI

/// The first-hour guide under the top-right HUD buttons: a card with the
/// ledger and the five steps, or on a narrow or short screen a one-line
/// capsule that expands when activated. Spec: `platform-shells` /
/// First-hour guide.
struct FirstStepsCardView: View {
    let guide: FirstStepsGuide
    let layout: HUDLayout
    /// Holds whether the capsule is expanded and whether the stocks tray is open beside it.
    let hud: HUDViewModel
    let onExpand: () -> Void
    let onHide: () -> Void

    static let width: CGFloat = 300
    static let capsuleHeight: CGFloat = 32

    /// On iPhone the capsule's target is 44 points around a 36-point face.
    static func capsuleTargetHeight(layout: HUDLayout) -> CGFloat {
        layout.isPhone ? EventChipLayout.minimumTapSide : layout.focusableHeight(capsuleHeight)
    }

    /// The capsule beside an open stocks tray: the net, then the words, drop out to fit it.
    nonisolated static let trayCapsuleWidth: CGFloat = 104

    var body: some View {
        if layout.collapsesFirstSteps, !hud.isFirstStepsExpanded {
            capsule
        } else {
            card
        }
    }

    private var netColor: Color {
        guide.ledger.isNegative ? .red : .primary
    }

    private var countText: some View {
        Text(l10n: "firstSteps.progress", guide.metCount, guide.stepCount).font(.caption.weight(.semibold))
    }

    private var capsule: some View {
        Button(action: onExpand) {
            // One line that never breaks "First / step / s": the net drops out before the count does.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) {
                    countText
                    Text(l10n: "firstSteps.net", FirstStepsLedger.money(guide.ledger.net))
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(guide.ledger.isNegative ? .red : .secondary)
                }
                countText
                Label {
                    Text(verbatim: "\(guide.metCount)/\(guide.stepCount)").font(.caption.weight(.semibold))
                } icon: {
                    Image(systemName: "checklist")
                }
            }
            .hudOneLine(minimumScale: 0.6)
            .hudChromeTypeSize()
            .padding(.horizontal, 12)
            .frame(minHeight: layout.isPhone ? 36 : layout.focusableHeight(Self.capsuleHeight))
            .background(.thinMaterial, in: Capsule())
            .frame(minHeight: Self.capsuleTargetHeight(layout: layout))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // The iPhone's stocks stand at the bottom, so its capsule keeps its width.
        .frame(maxWidth: hud.isStocksTrayOpen && !layout.isPhone ? Self.trayCapsuleWidth : nil, alignment: .trailing)
        .accessibilityLabel(GameText.string(
            "firstSteps.a11y.collapsed",
            guide.metCount,
            guide.stepCount,
            FirstStepsLedger.spokenMoney(guide.ledger.net)
        ))
        .accessibilityValue(GameText.string("a11y.collapsed"))
        .accessibilityHint(GameText.string("firstSteps.showHint"))
    }

    /// Scrolls, looking the same, on a screen too short to hold it.
    private var card: some View {
        let shape = RoundedRectangle(cornerRadius: HUDMetrics.cornerRadius, style: .continuous)
        return ViewThatFits(in: .vertical) {
            cardContent
            ScrollView { cardContent }
        }
        .background(.thinMaterial, in: shape)
        .clipShape(shape)
        .onTapGesture { if layout.collapsesFirstSteps { hud.collapseFirstSteps() } }
        .accessibilityElement(children: .contain)
        .accessibilityValue(layout.collapsesFirstSteps ? GameText.string("a11y.expanded") : "")
        .accessibilityActions {
            if layout.collapsesFirstSteps {
                Button(GameText.string("firstSteps.collapse")) { hud.collapseFirstSteps() }
            }
        }
    }

    private var cardContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(l10n: "firstSteps.title").font(.headline)
                Text(verbatim: "\(guide.metCount)/\(guide.stepCount)")
                    .font(.system(.subheadline, design: .monospaced))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
                Button(action: onHide) {
                    Image(systemName: "xmark")
                        .imageScale(.medium)
                        .padding(8)
                        .background(.thinMaterial, in: Circle())
                        .frame(minHeight: layout.focusableHeight(36))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(GameText.string("firstSteps.hide"))
            }
            ledger
            Text(l10n: "firstSteps.perCollection")
                .font(.caption)
                .foregroundStyle(.secondary)
            ForEach(guide.steps(idiom: layout.idiom), id: \.title) { step in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: step.isMet ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(step.isMet ? .green : .secondary)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(step.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(step.isMet ? .secondary : .primary)
                        Text(step.reason).font(.caption).foregroundStyle(.secondary)
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityValue(step.isMet ? GameText.string("a11y.done") : GameText.string("a11y.open"))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(width: Self.width, alignment: .leading)
    }

    private var ledger: some View {
        HStack(spacing: 6) {
            figure(FirstStepsLedger.taxTitle, guide.ledger.tax)
            figure(FirstStepsLedger.upkeepTitle, guide.ledger.upkeep)
            figure(FirstStepsLedger.netTitle, guide.ledger.net, color: netColor)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private func figure(_ label: String, _ amount: Int64, color: Color = .primary) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label.uppercased(with: Language.current.locale)).font(.caption2).foregroundStyle(.secondary)
            Text(FirstStepsLedger.money(amount)).font(.system(.callout, design: .monospaced)).foregroundStyle(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(FirstStepsLedger.spokenMoney(amount))
    }
}
