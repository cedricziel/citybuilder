import CityCore

/// The forms of a good's name that a sentence asks for. Most goods are mass
/// nouns and never change. Spec: `localization`.
extension Good {
    /// The name that follows `count`: "1 plank", "2 planks". German lists a
    /// good as "Werkzeug" but counts "2 Werkzeuge".
    func name(counting count: Int, in language: Language = .current) -> String {
        let name = GameText.string(nameKey, in: language)
        guard count == 1 else {
            return switch self {
            case .bread: GameText.string("good.bread.many", in: language)
            case .tools: GameText.string("good.tools.many", in: language)
            default: name
            }
        }
        return switch self {
        case .hops: GameText.string("good.hops.one", in: language)
        case .planks: GameText.string("good.planks.one", in: language)
        case .tools: GameText.string("good.tools.one", in: language)
        case .herbs: GameText.string("good.herbs.one", in: language)
        case .teaLeaves: GameText.string("good.teaLeaves.one", in: language)
        case .coffeeCherries: GameText.string("good.coffeeCherries.one", in: language)
        case .grapes: GameText.string("good.grapes.one", in: language)
        default: name
        }
    }

    /// Whether the name as a subject takes a plural verb: "Hops sail", but in
    /// German "Hopfen segelt".
    var takesPluralVerb: Bool {
        switch self {
        case .planks, .herbs, .teaLeaves, .coffeeCherries, .grapes: true
        case .hops, .tools: Language.current != .de
        default: false
        }
    }

    /// The name after a German dative preposition: "an Brettern". English
    /// keeps the plural.
    var dativeName: String {
        switch self {
        case .planks: GameText.string("good.planks.dative")
        case .herbs: GameText.string("good.herbs.dative")
        case .teaLeaves: GameText.string("good.teaLeaves.dative")
        default: displayName
        }
    }
}
