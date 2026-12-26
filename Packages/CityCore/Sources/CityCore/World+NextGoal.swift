import Foundation

/// What a town that knows the basics works toward next. Spec:
/// `platform-shells` / A next goal follows First steps.
public enum NextGoal: Equatable, Sendable {
    /// The first merchants: one row per thing they need, in card order.
    case merchants([GoodGoal])
    case age(AgeGoal)
}

public struct GoodGoal: Equatable, Sendable {
    public let good: Good
    /// The town has shown that it can get the good, not that it has enough.
    public let isTicked: Bool
    /// Research still to do before the good can be made, prerequisites first.
    public let missingResearch: [Tech]
}

/// The age after this one, and what opens it.
public struct AgeGoal: Equatable, Sendable {
    public let age: Age
    public let research: Tech
    public let tier: HouseTier
    /// Residents of `tier` or above that `research` needs, and has.
    public let required: Int
    public let residents: Int
}

public extension World {
    /// The player's next goal, nil in the last age. Changes nothing. It does
    /// not look at First steps, chapters or scenarios: the card does.
    func nextGoal() -> NextGoal? {
        guard let next = age.next else { return nil }
        if !hasHadMerchants, let rows = merchantGoals() {
            return .merchants(rows)
        }
        let opening = Tech.allCases.first { $0.era == next }
        guard let opening, let gate = opening.eraGate else { return nil }
        return .age(AgeGoal(
            age: next, research: opening, tier: gate.tier,
            required: gate.residents, residents: residents(atLeast: gate.tier)
        ))
    }

    /// The buildings that turn nothing into `good`, inputs first, each the one
    /// that needs the least research. Empty while the good is out of reach.
    func chain(for good: Good) -> [BuildingKind] {
        guard let kind = easiestProducer(of: good)?.kind else { return [] }
        let inputs = ProductionCatalog.recipe(for: kind)?.inputs ?? [:]
        var chain: [BuildingKind] = []
        for input in Good.allCases where inputs[input] != nil {
            chain += self.chain(for: input).filter { !chain.contains($0) }
        }
        return chain + [kind]
    }
}

private extension World {
    /// Merchants now, or in a kept season.
    var hasHadMerchants: Bool {
        residents(atLeast: .merchants) > 0
            || statistics.seasons.contains { $0.residents[.merchants, default: 0] > 0 }
    }

    /// The house's own list of what merchants need, plus food and without
    /// what citizens already need; nil while one of them is out of reach.
    func merchantGoals() -> [GoodGoal]? {
        let known = HouseTier.citizens.needs(in: culture)
        let order: [Good] = [.food, .bread, .cloth, culture.luxury, .tools]
        let goods = bindingNeeds(of: .merchants, for: .player, advancing: true)
            .filter { $0 == .food || !known.contains($0) }
            .sorted { (order.firstIndex(of: $0) ?? order.count) < (order.firstIndex(of: $1) ?? order.count) }
        let stored = playerStoredGoods()
        var rows: [GoodGoal] = []
        for good in goods {
            guard let missing = missingResearch(for: good) else { return nil }
            let isTicked = good == .food ? hasKeptAWinter : stored.contains(good) || wasSeen(good)
            rows.append(GoodGoal(good: good, isTicked: isTicked, missingResearch: missing))
        }
        return rows
    }

    func playerStoredGoods() -> Set<Good> {
        var goods: Set<Good> = []
        for store in goodsBuffers(of: .player) where store.state == .operational {
            for (good, amount) in stockpiles[store.id]?.contents ?? [:] where amount > 0 {
                goods.insert(good)
            }
        }
        return goods
    }

    /// A kept or running season had `good` in the stores or used by houses.
    func wasSeen(_ good: Good) -> Bool {
        (statistics.seasons + [statistics.current]).contains { record in
            record.goods[good].map { $0.stored > 0 || $0.usedByHouses > 0 } ?? false
        }
    }

    /// A kept winter ended with food in the stores and no fewer residents
    /// than the autumn before.
    var hasKeptAWinter: Bool {
        zip(statistics.seasons, statistics.seasons.dropFirst()).contains { autumn, winter in
            let before = autumn.residents.values.reduce(0, +)
            return winter.season % Season.allCases.count == Season.winter.rawValue
                && winter.goods[.food, default: GoodFlow()].stored > 0
                && before > 0 && winter.residents.values.reduce(0, +) >= before
        }
    }

    /// The research the shortest chain to `good` still needs, nil when no
    /// chain can be built in this age.
    func missingResearch(for good: Good) -> [Tech]? {
        easiestProducer(of: good)?.missing
    }

    /// The building that makes `good` with the least research still to do.
    func easiestProducer(of good: Good) -> (kind: BuildingKind, missing: [Tech])? {
        BuildingKind.allCases
            .filter { ProductionCatalog.recipe(for: $0)?.outputs[good] != nil && $0.isBuildable(in: culture) }
            .filter { kind in !(kind.obsoletedBy.map(research.isResearched) ?? false) }
            .compactMap { kind in missingResearch(toRun: kind).map { (kind: kind, missing: $0) } }
            .min { $0.missing.count < $1.missing.count }
    }

    /// The research `kind` and the chain that feeds it still need.
    func missingResearch(toRun kind: BuildingKind) -> [Tech]? {
        guard var missing = Tech.unlocking(kind).map(missingResearch(upTo:)) ?? [] else { return nil }
        let inputs = ProductionCatalog.recipe(for: kind)?.inputs ?? [:]
        for input in Good.allCases where inputs[input] != nil {
            guard let more = missingResearch(for: input) else { return nil }
            missing += more.filter { !missing.contains($0) }
        }
        return missing
    }

    /// `tech` and its prerequisites not yet researched; nil when one of them
    /// opens an age or belongs to a later one.
    func missingResearch(upTo tech: Tech) -> [Tech]? {
        if research.isResearched(tech) { return [] }
        guard tech.era == nil, tech.age <= age else { return nil }
        var missing: [Tech] = []
        for prerequisite in tech.prerequisites {
            guard let more = missingResearch(upTo: prerequisite) else { return nil }
            missing += more.filter { !missing.contains($0) }
        }
        return missing + [tech]
    }
}
