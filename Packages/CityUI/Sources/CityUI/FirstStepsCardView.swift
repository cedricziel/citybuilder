import CityCore
import SwiftUI

/// The guide under the top-right HUD buttons: a card with its steps, or on a
/// narrow or short screen a one-line capsule that expands when activated. The
/// first-hour guide adds its ledger. Spec: `platform-shells` / First-hour
/// guide, Sailing steps, A next goal follows First steps.
struct FirstStepsCardView: View {
    let guide: GuideCard
    let layout: HUDLayout
    /// Holds whether the capsule is expanded and whether the stocks tray is open beside it.
    let hud: HUDViewModel
    let onExpand: () -> Void
    /// A row that leads somewhere was tapped.
    let onRow: (GuideTap) -> Void
    let onFold: () -> Void
    var headingFont: Font = .headline

    static let width: CGFloat = 300
    static let capsuleHeight: CGFloat = 32
    /// The fold button's target.
    static let foldTarget: CGFloat = 44

    /// On a touch screen the capsule's target is 44 points, more than its face.
    static func capsuleTargetHeight(layout: HUDLayout) -> CGFloat {
        layout.isPhone || layout.idiom == .pad
            ? EventChipLayout.minimumTapSide : layout.focusableHeight(capsuleHeight)
    }

    /// The capsule beside an open stocks tray: the net, then the words, drop out to fit it.
    nonisolated static let trayCapsuleWidth: CGFloat = 104

    var body: some View {
        if layout.showsGuideCapsule(hud) {
            capsule
        } else {
            card
        }
    }

    private var isReady: Bool {
        guide.foot?.isReady == true
    }

    private var spokenCapsule: String {
        guard isReady, case .nextGoal = guide, let line = guide.foot else { return guide.spokenCollapsed }
        return "\(guide.spokenCollapsed). \(line.title)"
    }

    private var countText: some View {
        Text(guide.collapsedText).font(.caption.weight(.semibold))
    }

    private var capsule: some View {
        Button(action: onExpand) {
            // One line that never breaks "First / step / s": the net drops out before the count does.
            ViewThatFits(in: .horizontal) {
                if let ledger = guide.ledger {
                    HStack(spacing: 6) {
                        countText
                        Text(l10n: "firstSteps.net", FirstStepsLedger.money(ledger.net))
                            .font(.system(.caption, design: .monospaced))
                            .foregroundStyle(ledger.isNegative ? .red : .secondary)
                    }
                }
                countText
                if guide.stepCount > 0 {
                    Label {
                        Text(verbatim: "\(guide.metCount)/\(guide.stepCount)").font(.caption.weight(.semibold))
                    } icon: {
                        Image(systemName: "checklist")
                    }
                }
            }
            .hudOneLine(minimumScale: 0.6)
            .hudChromeTypeSize()
            .padding(.horizontal, 12)
            .frame(minHeight: layout.isPhone ? 36 : layout.focusableHeight(Self.capsuleHeight))
            .foregroundStyle(isReady ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
            .background(isReady ? AnyShapeStyle(PortButtonStyle.green) : AnyShapeStyle(.thinMaterial), in: Capsule())
            .frame(minHeight: Self.capsuleTargetHeight(layout: layout))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // The iPhone's stocks stand at the bottom, so its capsule keeps its width.
        .frame(maxWidth: hud.isStocksTrayOpen && !layout.isPhone ? Self.trayCapsuleWidth : nil, alignment: .trailing)
        // Green says it to the eye; the line's words say it to the ear.
        .accessibilityLabel(spokenCapsule)
        .accessibilityValue(GameText.string("a11y.collapsed"))
        .accessibilityHint(GameText.string("firstSteps.showHint"))
    }

    /// Scrolls, looking the same, on a screen too short to hold it.
    private var card: some View {
        let shape = RoundedRectangle(cornerRadius: HUDMetrics.cornerRadius, style: .continuous)
        return content
            .background(.thinMaterial, in: shape)
            .clipShape(shape)
            .anchorPreference(key: GuideCardBounds.self, value: .bounds) { $0 }
            .onTapGesture { if layout.collapsesFirstSteps { hud.foldFirstSteps() } }
            .accessibilityElement(children: .contain)
            .accessibilityValue(layout.collapsesFirstSteps ? GameText.string("a11y.expanded") : "")
            .accessibilityActions {
                if layout.collapsesFirstSteps {
                    Button(GameText.string("firstSteps.collapse")) { hud.foldFirstSteps() }
                }
            }
    }

    @ViewBuilder
    private var content: some View {
        if case let .settlement(line) = guide {
            foot(line)
        } else {
            ViewThatFits(in: .vertical) {
                VStack(spacing: 0) {
                    cardContent
                    if let line = guide.foot { foot(line) }
                }
                scrolledContent
            }
        }
    }

    /// With a line at the foot, the title and the line stay while the rows scroll between them.
    @ViewBuilder
    private var scrolledContent: some View {
        if let line = guide.foot {
            VStack(spacing: 0) {
                heading
                    .padding(.horizontal, 14)
                    .padding(.top, 12)
                    .padding(.bottom, 4)
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) { details }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                }
                foot(line)
            }
            .frame(width: Self.width)
        } else {
            ScrollView { cardContent }
        }
    }

    private func foot(_ line: SettlementLine) -> some View {
        SettlementLineView(line: line) {
            if layout.collapsesFirstSteps { hud.collapseFirstSteps() }
            onRow(line.tap)
        }
        .frame(width: Self.width)
    }

    private var cardContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            heading
            if let subtitle = guide.subtitle {
                Text(subtitle).font(.caption).foregroundStyle(.secondary)
            }
            details
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(width: Self.width, alignment: .leading)
    }

    private var heading: some View {
        GuideHeading(title: guide.title, count: "\(guide.metCount)/\(guide.stepCount)", font: headingFont) {
            Button(action: onFold) {
                Image(systemName: "chevron.up")
                    .font(.footnote.weight(.bold))
                    .frame(width: 32, height: 32)
                    .background(.thinMaterial, in: Circle())
                    .frame(width: Self.foldTarget, height: layout.focusableHeight(Self.foldTarget))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(GameText.string("firstSteps.collapse"))
        }
        // The target reaches into the card's padding, so the heading stays where it was.
        .padding(.vertical, -6)
        .padding(.trailing, -8)
    }

    @ViewBuilder
    private var details: some View {
        if let amounts = guide.ledger {
            ledger(amounts)
            Text(l10n: "firstSteps.perCollection")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        ForEach(guide.rows(idiom: layout.idiom), id: \.title) { step in
            if guide.isList { Divider() }
            if let tap = step.tap {
                Button {
                    if layout.collapsesFirstSteps { hud.collapseFirstSteps() }
                    onRow(tap)
                } label: {
                    row(step).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            } else {
                row(step)
            }
        }
    }

    private func row(_ step: FirstStep) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: step.isMet ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(step.isMet ? .green : .secondary)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(step.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(step.isMet ? .secondary : .primary)
                if !step.reason.isEmpty {
                    Text(step.reason).font(.caption).foregroundStyle(.secondary)
                }
            }
            if guide.isList, step.tap != nil {
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity, minHeight: guide.isList || step.tap != nil ? 44 : nil, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityValue(step.isMet ? GameText.string("a11y.done") : GameText.string("a11y.open"))
    }

    private func ledger(_ amounts: FirstStepsLedger) -> some View {
        HStack(spacing: 6) {
            figure(FirstStepsLedger.taxTitle, amounts.tax)
            figure(FirstStepsLedger.upkeepTitle, amounts.upkeep)
            figure(FirstStepsLedger.netTitle, amounts.net, color: amounts.isNegative ? .red : .primary)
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
