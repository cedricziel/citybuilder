import CityCore

/// The sentences of an island game's missing luxury. Those with a crop in them
/// are written out per garden, because German verbs and articles follow it.
/// Spec: `platform-shells` / The game says why a family moved back down, The
/// house card says why the luxury is missing.
enum ShortageWords {
    static func lead(_ culture: Culture, in language: Language = .current) -> String {
        GameText.string("shortage.onlyMissing", luxury(culture, in: language), in: language)
    }

    /// Until when the market is sold out, then where the crop is; while the
    /// market has some left, only that.
    static func reason(
        _ supply: LuxurySupply, culture: Culture, in language: Language = .current, island name: (IslandID) -> String
    ) -> String {
        guard let season = supply.soldOutUntil else {
            return GameText.string("shortage.marketHasSome", luxury(culture, in: language), in: language)
        }
        let market = GameText.string("shortage.soldOut", word(season, in: language), in: language)
        let crop = crop(supply.source, culture: culture, in: language, island: name)
        return [market, crop].compactMap(\.self).joined(separator: " ")
    }

    /// The banner's text: the island a ship fetches the crop from, or what the market has.
    static func banner(
        _ supply: LuxurySupply, culture: Culture, in language: Language = .current, island name: (IslandID) -> String
    ) -> String {
        let garden = culture.luxuryChain.garden.rawValue
        if let island = supply.source.island {
            // While the market still has some, "none left" would be untrue.
            let key = supply.soldOutUntil == nil ? "lostLuxury.shipAndMarket" : "lostLuxury.ship"
            return GameText.string("\(key).\(garden)", name(island), in: language)
        }
        guard let season = supply.soldOutUntil else {
            return GameText.string("lostLuxury.marketHasSome.\(garden)", in: language)
        }
        return GameText.string("lostLuxury.soldOut.\(garden)", word(season, in: language), in: language)
    }

    /// What the market sells each season, and what the merchants drink at most.
    static func drinks(sells: Int, drinks: Int, culture: Culture, in language: Language = .current) -> String {
        GameText.string("market.drinks.\(culture.luxuryChain.garden.rawValue)", sells, drinks, in: language)
    }

    private static func crop(
        _ source: LuxurySupply.Source, culture: Culture, in language: Language, island name: (IslandID) -> String
    ) -> String? {
        let garden = culture.luxuryChain.garden.rawValue
        switch source {
        case let .grows(on: island):
            return GameText.string("shortage.grows.\(garden)", name(island), in: language)
        case let .waits(units, on: island):
            let amount = PortHomeSection.amount(units, culture.luxuryChain.raw, in: language)
            return GameText.string(units == 1 ? "shortage.waits.one" : "shortage.waits.many", amount, name(island), in: language)
        case .tooLittle:
            return GameText.string("shortage.tooLittle", in: language)
        case .nowhere:
            return GameText.string("shortage.nowhere.\(garden)", in: language)
        case .onTheWay:
            return nil
        }
    }

    private static func luxury(_ culture: Culture, in language: Language) -> String {
        GameText.inSentence(GameText.string(culture.luxury.nameKey, in: language), in: language)
    }

    private static func word(_ season: Season, in language: Language) -> String {
        GameText.inSentence(GameText.string(season.nameKey, in: language), in: language)
    }
}
