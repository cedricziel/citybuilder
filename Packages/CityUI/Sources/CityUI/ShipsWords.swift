import CityCore

/// The sentences of "Ships & islands" that follow the culture's crop. German
/// verbs follow it, so they are written out per garden. Spec: `localization`.
enum ShipsWords {
    /// "Your citizens want beer".
    static func wishTitle(_ culture: Culture) -> String {
        GameText.string(
            "ships.wish.title",
            GameText.inSentence(GameText.string(culture.tierNameKey(.citizens))),
            GameText.inSentence(culture.luxuryChain.good.displayName)
        )
    }

    static func wishDetail(_ culture: Culture, island: String) -> String {
        GameText.string("ships.wish.grows.\(culture.luxuryChain.garden.rawValue)", island)
    }

    static func cropNote(_ culture: Culture) -> String {
        GameText.string("ships.island.crop.\(culture.luxuryChain.garden.rawValue)")
    }
}
