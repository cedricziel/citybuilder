import CityCore

/// The sentences of an island game's first voyage. Those with a crop in them
/// are written out per garden, because German verbs, articles and pronouns
/// follow it. Spec: `localization`.
enum SailingWords {
    /// Goods the idle ship's banner names at most.
    static let idleGoods = 3

    static func questionTitle(_ culture: Culture) -> String {
        GameText.string(
            "sailing.question.title",
            GameText.inSentence(GameText.string(culture.tierNameKey(.citizens))),
            GameText.inSentence(culture.luxury.displayName)
        )
    }

    static func question(_ culture: Culture, island: String) -> String {
        GameText.string("sailing.question.text.\(culture.luxuryChain.garden.rawValue)", island)
    }

    static func thanksTitle(_ culture: Culture) -> String {
        GameText.string("sailing.thanks.title", culture.luxury.displayName)
    }

    static func thanks(_ culture: Culture, island: String) -> String {
        GameText.string("sailing.thanks.text.\(culture.luxuryChain.garden.rawValue)", island)
    }

    /// What waits on the colony for the ship, the largest amounts first.
    static func idle(island: String, stock: [Good: Int]) -> String {
        let goods = stock.filter { $0.value > 0 }
            .sorted { ($1.value, $0.key.rawValue) < ($0.value, $1.key.rawValue) }
            .prefix(idleGoods)
            .map { PortHomeSection.amount($0.value, $0.key) }
        return goods.isEmpty
            ? GameText.string("sailing.idle.empty", island)
            : GameText.string("sailing.idle.text", island, goods.joined(separator: ", "))
    }
}
