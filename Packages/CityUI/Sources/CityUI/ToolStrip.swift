import CityCore
import Foundation
import SwiftUI

/// Text on the tool strip. Spec: `platform-shells` / Tool strip.
public enum ToolStripText {
    /// `paintingRoad` only matters on Apple TV, where select toggles road
    /// painting. `inReach` is the armed hut's trees or forester's open
    /// grass at its candidate site (`GameSession.armedInReachCount`).
    /// `warning` is `GameSession.armedWarning`. `draggingRow` is Apple TV's too: select has set a row's start.
    public static func hint(
        for tool: BuildTool, idiom: HUDIdiom, paintingRoad: Bool = false, draggingRow: Bool = false, inReach: Int? = nil,
        warning: String? = nil
    ) -> String {
        let hint = if case let .decorate(kind) = tool, idiom == .tv, !kind.isDear {
            GameText.string(draggingRow ? "tool.rowStop" : "tool.rowStart")
        } else {
            baseHint(for: tool, idiom: idiom, paintingRoad: paintingRoad, inReach: inReach)
        }
        guard let warning else { return hint }
        return "\(hint) · \(warning)"
    }

    private static func baseHint(for tool: BuildTool, idiom: HUDIdiom, paintingRoad: Bool, inReach: Int?) -> String {
        let name = GameText.inSentence(tool.displayName)
        // The Apple TV remote's touch surface clicks, so its hints say so.
        let touch = idiom == .phone || idiom == .pad
        let count: String? = if case let .place(kind) = tool, let inReach { inReachText(kind, count: inReach) } else { nil }
        let base = switch (tool, idiom) {
        case (.inspect, _): ""
        case (.decorate, _): decorateHint(idiom: idiom, name: name)
        case (.demolish, _): if touch { GameText.string("tool.demolishHint.tap") } else { GameText.string("tool.demolishHint.click") }
        case (.place(.road), .tv): if paintingRoad { GameText.string("tool.roadStop") } else { GameText.string("tool.roadStart") }
        case (.place, .tv): GameText.string("tool.placeTV", name)
        // Touch positions a building first: a tap shows the nudge arrows, and the check places it.
        case (.place(.road), .phone), (.place(.road), .pad): GameText.string("tool.dragPlace.tap", name)
        case (.place, .phone), (.place, .pad): positionHint(idiom: idiom, counted: count != nil)
        case (.place, _): GameText.string("tool.dragPlace.click", name)
        }
        guard let count else { return base }
        // The Apple TV instruction ends in a sentence, so the count leads.
        return idiom == .tv ? "\(count) · \(base)" : "\(base) · \(count)"
    }

    private static func decorateHint(idiom: HUDIdiom, name: String) -> String {
        if idiom == .tv { return GameText.string("tool.placeTV", name) }
        return idiom.isTouch ? GameText.string("tool.decorate.tap") : GameText.string("tool.decorate.click")
    }

    /// With a count after it the full hint overflows a small phone's strip, and so it does beside the material costs.
    private static func positionHint(idiom: HUDIdiom, counted: Bool) -> String {
        if counted { return GameText.string("tool.positionPlace.short") }
        return idiom == .phone ? GameText.string("tool.positionPlace.phone") : GameText.string("tool.positionPlace")
    }

    /// "18 trees in reach" for a hut's site, "12 open grass in reach" for a forester's.
    static func inReachText(_ kind: BuildingKind, count: Int) -> String? {
        switch kind {
        case .lumberjackHut: GameText.string("aoe.trees", count)
        case .forester: GameText.string("aoe.grass", count)
        default: nil
        }
    }
}

/// Spec: `platform-shells` / Tool strip.
public extension GameSession {
    /// Cost of the currently-armed building (0 if no place tool armed).
    var armedToolCost: Int64 {
        switch selectedTool {
        case let .place(kind): BuildingCatalog.spec(for: kind).cost
        case let .decorate(kind): kind.price
        case .inspect, .demolish: 0
        }
    }

    /// The tool strip's material chips: the hovered tile's when there is
    /// one, otherwise the camera-center tile's, so touch players see them
    /// before the first tap. Nil when the armed tool needs no materials.
    var armedCostBreakdown: [Good: GhostCost]? {
        if let ghost = ghostState() { return ghost.costBreakdown }
        guard case let .place(kind) = selectedTool else { return nil }
        return costBreakdown(for: kind, anchor: viewedTile)
    }

    /// The building whose art the map should load ahead: the one being placed, or the armed one the
    /// player can pay for, so that looking through the tools loads nothing that cannot be placed.
    var kindToPrepare: BuildingKind? {
        if let pendingPlacement { return pendingPlacement.kind }
        guard case let .place(kind) = activeTool, world.economy.balance >= armedToolCost else { return nil }
        return kind
    }

    /// Whether the armed building would start where the strip looks, so a short good is only waited for.
    internal var armedCanStart: Bool {
        if let site = ghostSite() { return isValidPlacement(site.item, at: site.tile) }
        return world.economy.balance >= armedToolCost
    }

    /// Trees or open grass the armed hut or forester would reach at its
    /// candidate site: the pending placement, else the hovered tile, else
    /// on touch the camera-center tile, as for the material chips. Nil for
    /// other tools, without a candidate site, or where the building can't
    /// go (`add-forestry` D5).
    func armedInReachCount(idiom: HUDIdiom) -> Int? {
        guard let (kind, anchor) = armedCandidateSite(idiom: idiom),
              ToolStripText.inReachText(kind, count: 0) != nil, isValidPlacement(kind, at: anchor)
        else { return nil }
        return world.catchmentCount(kind: kind, anchor: anchor, owner: .player)
    }

    /// What the tool strip adds to its hint. With a pointer or a remote no
    /// placement waits with its reason beside it, so rock under the preview is
    /// named here before the click; otherwise the first-hour guide's warning.
    internal func armedWarning(idiom: HUDIdiom) -> String? {
        let site = ghostSite().flatMap { site in site.item.building.map { (kind: $0, tile: site.tile) } }
        if !idiom.isTouch, let (kind, tile) = site, case .rejected(.rockKeptForMines) = world.canPlace(kind, at: tile) {
            return PlacementRejectionText.message(for: .rockKeptForMines)
        }
        return armedGuideWarning(idiom: idiom)
    }

    /// The building and site the tool strip describes: the pending
    /// placement, else the armed building at the hovered tile, else on
    /// touch at the camera-center tile.
    internal func armedCandidateSite(idiom: HUDIdiom) -> (kind: BuildingKind, anchor: TileCoordinate)? {
        if let pending = pendingPlacement { return pending.kind.map { ($0, pending.anchor) } }
        // The view's middle is read only where it is used, so that a pan redraws nothing else.
        guard case let .place(armed) = selectedTool, let tile = hoveredTile ?? (idiom.isTouch ? viewedTile : nil) else { return nil }
        return (armed, tile)
    }
}

/// The armed tool's sprite, name, cost, hint, material chips and cancel.
struct ToolStripView: View {
    let session: GameSession
    let idiom: HUDIdiom

    var body: some View {
        // A view builder takes no plain `_ =`.
        // swiftlint:disable:next redundant_discardable_let
        let _ = session.bodyProbe?(.toolStrip)
        let tool = session.selectedTool
        if tool != .inspect {
            ToolStripLayout {
                Color.clear
                    .background(.thinMaterial, in: RoundedRectangle(cornerRadius: HUDMetrics.cornerRadius, style: .continuous))
                    .toolStripPart(.background)
                art(tool)
                    .accessibilityHidden(true)
                    .toolStripPart(.art)
                title(tool)
                    .lineLimit(1)
                    .accessibilityElement(children: .combine)
                    .accessibilitySortPriority(3)
                    .toolStripPart(.title)
                VStack(alignment: .leading, spacing: 0) {
                    Text(ToolStripText.hint(
                        for: tool, idiom: idiom, paintingRoad: session.isPaintingRoad, draggingRow: session.rowDrag != nil,
                        inReach: session.armedInReachCount(idiom: idiom), warning: session.armedWarning(idiom: idiom)
                    ))
                    .lineLimit(Self.captionLines(idiom: idiom))
                    .fixedSize(horizontal: false, vertical: true)
                    roadLine
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
                .accessibilityElement(children: .combine)
                .accessibilitySortPriority(1)
                .toolStripPart(.hint)
                if let breakdown = session.armedCostBreakdown, !breakdown.isEmpty {
                    Rectangle()
                        .fill(.separator)
                        .toolStripPart(.separator)
                    chips(breakdown)
                        .accessibilityElement(children: .contain)
                        .accessibilitySortPriority(2)
                        .toolStripPart(.chips)
                    reservedChips(breakdown)
                        .hidden()
                        .accessibilityHidden(true)
                        .toolStripPart(.reservedChips)
                }
                Button(action: session.clearTool) {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: ToolStripArrangement.cancelWidth, height: ToolStripArrangement.cancelWidth)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(GameText.string("tools.cancel"))
                .toolStripPart(.cancel)
            }
            .accessibilityElement(children: .contain)
            .hudChromeTypeSize()
        }
    }

    /// The road line under the hint. Both lines it can be are laid out unseen and flat, so the
    /// strip is as wide with the line as without it.
    @ViewBuilder
    private var roadLine: some View {
        ForEach(session.roadLineReserve(idiom: idiom), id: \.self) { line in
            Text(line).lineLimit(1).hidden().frame(height: 0)
        }
        if let line = session.armedRoadLine(idiom: idiom) {
            Text(line).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func chips(_ breakdown: [Good: GhostCost]) -> some View {
        let canStart = session.armedCanStart
        return chipRow(breakdown) { good, cost in
            let label = Self.label(for: good, cost: cost, canStart: canStart)
            GoodChipView(
                good: good,
                text: "\(cost.have)/\(cost.need)",
                color: Self.color(for: cost.status),
                help: label
            )
            .accessibilityLabel(label)
        }
    }

    /// The chips as wide as a six-digit stock makes them.
    private func reservedChips(_ breakdown: [Good: GhostCost]) -> some View {
        chipRow(breakdown) { good, cost in
            GoodChipView(good: good, text: "999999/\(cost.need)")
        }
    }

    private func chipRow(
        _ breakdown: [Good: GhostCost], @ViewBuilder chip: @escaping (Good, GhostCost) -> some View
    ) -> some View {
        let costs = Good.allCases.compactMap { good in breakdown[good].map { (good: good, cost: $0) } }
        return HStack(spacing: ToolStripArrangement.spacing) {
            ForEach(costs, id: \.good) { chip($0.good, $0.cost) }
        }
    }

    @ViewBuilder
    private func art(_ tool: BuildTool) -> some View {
        let item: BuildItem? = switch tool {
        case let .place(kind): .building(kind)
        case let .decorate(kind): .decoration(kind)
        case .inspect, .demolish: nil
        }
        if let item {
            BuildingIconLoader.image(for: item, in: session.world.culture)
                .resizable()
                .interpolation(BuildingIconLoader.interpolation(for: item))
                .scaledToFit()
                .frame(width: ToolStripArrangement.artWidth, height: 28)
        } else {
            Image(systemName: "xmark")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.red)
                .frame(width: ToolStripArrangement.artWidth, height: 28)
        }
    }

    private func title(_ tool: BuildTool) -> some View {
        HStack(spacing: 0) {
            Text(tool.displayName).font(.subheadline.weight(.semibold))
            if session.armedToolCost > 0 {
                Text(verbatim: " · $\(session.armedToolCost)")
                    .font(.system(.subheadline, design: .monospaced).weight(.medium))
                    .foregroundStyle(.secondary)
            }
        }
    }

    /// An iPhone's strip is too narrow for the hint and a warning after it on one line.
    static func captionLines(idiom: HUDIdiom) -> Int {
        idiom == .phone ? 2 : 1
    }

    static func color(for status: CostStatus) -> Color {
        switch status {
        case .ok: .primary
        case .queueable: .orange
        case .blocked: .red
        }
    }

    /// With `canStart`, a short good reads as the placement bar says it.
    static func label(for good: Good, cost: GhostCost, canStart: Bool = false) -> String {
        let base = GameText.string("tool.cost", good.displayName, cost.have, cost.need)
        return switch cost.status {
        case .ok: base
        case .queueable where canStart:
            "\(base). \(PlacementBarContent.waitLine([PortHomeSection.amount(cost.need - cost.have, good)]))"
        case .queueable: GameText.string("tool.cost.waits", base)
        case .blocked: GameText.string("tool.cost.blocked", base)
        }
    }
}
