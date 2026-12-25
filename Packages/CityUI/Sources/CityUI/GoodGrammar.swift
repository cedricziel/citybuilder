import CityCore

/// The forms of a good's name that a sentence asks for. Most goods are mass
/// nouns and never change. Spec: `localization`.
extension Good {
    /// The name that follows `count`: "1 plank", "2 planks". German lists a
    /// good as "Werkzeug" but counts "2 Werkzeuge".
    func name(counting count: Int) -> String {
        guard count == 1 else {
            return switch self {
            case .bread: GameText.string("good.bread.many")
            case .tools: GameText.string("good.tools.many")
            default: displayName
            }
        }
        return switch self {
        case .hops: GameText.string("good.hops.one")
        case .planks: GameText.string("good.planks.one")
        case .tools: GameText.string("good.tools.one")
        case .herbs: GameText.string("good.herbs.one")
        case .teaLeaves: GameText.string("good.teaLeaves.one")
        case .coffeeCherries: GameText.string("good.coffeeCherries.one")
        case .grapes: GameText.string("good.grapes.one")
        default: displayName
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
