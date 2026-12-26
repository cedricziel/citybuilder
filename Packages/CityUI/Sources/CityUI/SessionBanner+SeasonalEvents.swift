import CityCore
import Foundation

/// Seasonal event banners, with their text from the events pack. Spec:
/// `seasonal-events` / Banner text; `platform-shells` / Seasonal events show
/// banners and a chip.
extension GameSession {
    /// The banner for a seasonal event, or nil for any other event.
    func seasonalEventBanner(for event: WorldEvent) -> SessionBanner? {
        switch event {
        case let .seasonalEventWarned(event, onset):
            return warningBanner(SeasonalEventOnset(event: event, season: onset))
        case .seasonalEventStarted(.festival):
            let end = world.seasonalEvents.festivalUntil.map { Self.endDate(of: $0, in: world) } ?? ""
            return Self.banner(.festival, .held, ["bonus": "\(world.difficulty.festivalTaxBonusPercent)", "date": end])
        case let .seasonalEventStarted(event):
            let end = world.seasonalEvents.active.map { Self.endDate(of: $0.lastTick, in: world) } ?? ""
            return Self.banner(event, .onset, ["date": end])
        case let .buildingCaughtFire(id, kind):
            let moment: SeasonalBannerKind = isAnswered(id) ? .ignitionCovered : .ignition
            return Self.banner(.fire, moment, ["building": GameText.inSentence(BuildTool.place(kind).displayName)])
        case let .seasonalEventEnded(event, toll):
            let moment: SeasonalBannerKind = switch (event.effect, toll.fires, toll.count) {
            case (.fire, 0, _): .endNoFire
            case (.fire, _, 0), (.blight, _, 0): .endNoLoss
            case (.festival, _, _): .missed
            default: .end
            }
            let values = [
                "count": "\(toll.count)", "buildings": GameText.string("count.building", toll.count),
                "residents": GameText.string("count.resident", toll.count)
            ]
            return Self.banner(event, moment, values)
        case let .demolitionRejected(id, .notEnoughMoney):
            guard let building = world.buildings[id] else { return nil }
            let text = building.kind == .ruins ? "banner.clearCost.ruins" : "banner.clearCost.burning"
            return SessionBanner(
                title: GameText.string("banner.noMoney"),
                description: GameText.string(
                    text,
                    HUDViewModel.formatMoney(World.clearingFee(for: building))
                )
            )
        default:
            return nil
        }
    }

    /// A player fire watch would answer a fire in `id`.
    private func isAnswered(_ id: EntityID) -> Bool {
        guard let target = world.buildings[id] else { return false }
        return world.buildings.values.contains { watch in
            watch.kind == .fireWatch && watch.owner == target.owner && watch.state == .operational
                && world.fireWatchCovers(watch, target)
        }
    }

    /// The burning building the chip's next tap goes to: the first in the
    /// order they caught fire that it hasn't gone to, and round again.
    func nextChipFire() -> Building? {
        let burning = (world.seasonalEvents.fire?.fires ?? []).compactMap { world.buildings[$0.building] }
        if burning.allSatisfy({ chipFiresShown.contains($0.id) }) { chipFiresShown = [] }
        let next = burning.first { !chipFiresShown.contains($0.id) }
        if let next { chipFiresShown.insert(next.id) }
        return next
    }

    /// What the event chip shows again: of a burning building, that it
    /// burns, else the warning.
    func seasonalChipBanner(for fire: Building?) -> SessionBanner? {
        // The same banner as the ignition's, covered or not, so it matches the one on screen.
        if let fire {
            return seasonalEventBanner(for: .buildingCaughtFire(building: fire.id, kind: fire.kind))
        }
        return world.currentSeasonalEvent.flatMap(warningBanner)
    }

    /// A hazard's warning, or a festival's request with its orders.
    private func warningBanner(_ onset: SeasonalEventOnset) -> SessionBanner? {
        guard onset.event.effect == .festival else { return Self.warningBanner(onset) }
        let pair = (world.seasonalEvents.festival?.orders ?? []).compactMap(world.order)
        guard let bread = pair.first, let luxury = pair.last, pair.count == 2 else { return nil }
        return Self.banner(onset.event, .request, [
            "bread": "\(bread.quantity)", "luxury": "\(luxury.quantity)",
            "luxuryGood": InspectorViewModel.goodName(luxury.good), "deadline": Self.endDate(of: bread.deadlineTick, in: world)
        ])
    }

    /// The warning of `onset`, as first shown and as the chip shows it again.
    static func warningBanner(_ onset: SeasonalEventOnset) -> SessionBanner? {
        banner(onset.event, .warning, ["season": GameText.inSentence(GameText.string(onset.season.nameKey))])
    }

    /// The pack's banner for `moment`, its placeholders filled.
    static func banner(
        _ event: SeasonalEvent, _ moment: SeasonalBannerKind, _ values: [String: String], in language: Language = .current
    ) -> SessionBanner? {
        guard let banner = event.banners[moment] else { return nil }
        return SessionBanner(
            title: fill(GameText.string(banner.titleKey, in: language), values),
            description: fill(GameText.string(banner.textKey, in: language), values)
        )
    }

    static func fill(_ text: String, _ values: [String: String]) -> String {
        values.reduce(text) { $0.replacingOccurrences(of: "{\($1.key)}", with: $1.value) }
    }

    /// "End of Summer 1203": the season of `tick`, as the HUD shows a date.
    static func endDate(of tick: UInt64, in world: World) -> String {
        GameText.string("banner.endOf", GameText.date(world.calendar.date(atTick: tick)))
    }
}
