import CityCore

// The next goal's words and where its rows lead. Spec: `platform-shells` / The goal lists what
// merchants need.

extension NextGoalGuide {
    var title: String {
        switch goal {
        case .merchants: GameText.string("goal.title", tierName(.merchants))
        case let .age(age): GameText.string("goal.title.age.\(age.age.rawValue)")
        }
    }

    /// "Merchants 1/5", or "Renaissance 0/2".
    var collapsedText: String {
        GameText.string("goal.progress", name, metCount, rowCount)
    }

    var spokenCollapsed: String {
        GameText.string("goal.a11y.collapsed", name, metCount, rowCount)
    }

    /// The line under the title; an age has none.
    var subtitle: String? {
        guard case .merchants = goal else { return nil }
        return GameText.string(metCount == rowCount ? "goal.tier.ready" : "goal.tier.sub")
    }

    func rows() -> [FirstStep] {
        switch goal {
        case let .merchants(rows):
            rows.map { row in
                let isMet = isTicked(row.good)
                return FirstStep(
                    title: title(of: row.good), reason: isMet ? "" : reason(for: row), isMet: isMet,
                    tap: isMet ? nil : tap(for: row)
                )
            }
        case let .age(age):
            ageRows(age)
        }
    }

    private var name: String {
        switch goal {
        case .merchants: tierName(.merchants)
        case let .age(age): age.age.displayName
        }
    }

    private func tierName(_ tier: HouseTier) -> String {
        tier.displayName(in: culture)
    }

    private func ageRows(_ age: AgeGoal) -> [FirstStep] {
        let isMet = age.residents >= age.required
        let residents = GameText.string(
            "goal.age.residents", age.required, GameText.inSentence(tierName(age.tier)), age.residents
        )
        return [
            FirstStep(title: residents, reason: "", isMet: isMet, tap: isMet ? nil : .build(.house)),
            FirstStep(
                title: GameText.string("goal.age.research", age.research.displayName), reason: "", isMet: false,
                tap: .research(age.research)
            )
        ]
    }

    private func title(of good: Good) -> String {
        switch good {
        case .food: GameText.string("goal.food")
        case .bread: GameText.string("goal.bread")
        case .cloth: GameText.string("goal.cloth")
        case .tools: GameText.string("goal.tools")
        default: GameText.string("goal.luxury.\(good.rawValue)")
        }
    }

    /// Food leads to farms and a research still to do to its panel; anything
    /// else is looked up in the town when tapped.
    private func tap(for row: GoodGoal) -> GuideTap {
        if row.good == .food { return .build(.farm) }
        return row.missingResearch.first.map(GuideTap.research) ?? .good(row.good)
    }

    /// How to get the good, with a research still to do named first.
    private func reason(for row: GoodGoal) -> String {
        let missing = row.missingResearch
        switch row.good {
        case .food: return GameText.string("goal.food.why")
        case .bread: return named(missing, hasWindmill ? "goal.bread.why.windmill" : "goal.bread.why")
        case .cloth: return GameText.string(missing.isEmpty ? "goal.cloth.why" : "goal.cloth.why.research")
        case .tools:
            if missing.contains(.mining) { return GameText.string("goal.tools.why.research") }
            return GameText.string(missing.isEmpty ? "goal.tools.why" : "goal.tools.why.metallurgy")
        // In an island game the luxury's crop does not grow at home.
        default: return named(missing, "goal.luxury.\(row.good.rawValue).why\(isIslandGame ? ".away" : "")")
        }
    }

    private func named(_ missing: [Tech], _ key: String) -> String {
        let line = GameText.string(key)
        guard !missing.isEmpty else { return line }
        return GameText.string("goal.why.first", missing.map(\.displayName).joined(separator: ", "), line)
    }
}

extension GameSession {
    /// A tap on an open row of the card under the top-right buttons.
    func follow(_ tap: GuideTap, animated: Bool) {
        switch tap {
        case let .sailing(step): showSailingStep(step, animated: animated)
        case let .research(tech): hud.researchFocus = tech
        case let .build(kind): withBuildRail { $0.reveal(kind, in: self) }
        case let .good(good): followGood(good, animated: animated)
        case let .settlement(island): showOffer(of: island, animated: animated)
        case .settlers: followSettlers()
        case let .buildPort(island): openPortTray(on: island, animated: animated)
        case let .islandPort(id):
            guard let port = world.buildings[id] else { return }
            selectAndCenter(port, animated: animated)
        }
    }

    /// The first thing that is missing for `good`: a building, a building's
    /// problem; else the card of the chain's last building (`show-the-next-goal` D3).
    private func followGood(_ good: Good, animated: Bool) {
        if good == world.culture.luxury, world.isIslandGame {
            showSailingSteps()
            // With every sailing step met no card comes up, and the tap goes on to the chain.
            if sailing.card != nil { return }
        }
        let chain = world.chain(for: good)
        let links = chain.map(standing)
        if let gap = links.firstIndex(where: \.isEmpty) { return follow(.build(chain[gap]), animated: animated) }
        let issues = snapshot.buildingIssues
        guard let building = links.joined().first(where: { issues[$0.id] != nil }) ?? links.last?.first
        else { return }
        selectAndCenter(building, animated: animated)
    }

    /// The player's buildings that make what `kind` makes, so a quern house
    /// still counts once windmills replace it.
    private func standing(_ kind: BuildingKind) -> [Building] {
        let outputs = Set(ProductionCatalog.recipe(for: kind)?.outputs.keys.map(\.self) ?? [])
        return world.buildings.values
            .filter { building in
                building.owner == .player
                    && ProductionCatalog.recipe(for: building.kind)?.outputs.keys.contains(where: outputs.contains) == true
            }
            .sorted { $0.id.raw < $1.id.raw }
    }
}
