import Testing
@testable import CityCore
@testable import CityUI

// The words of "Ships & islands" that follow the culture, per language. Spec:
// `localization`.

private struct Words: Sendable, CustomTestStringConvertible {
    let culture: Culture
    let language: Language
    let title: String
    let grows: String
    let note: String

    var testDescription: String {
        "\(culture.rawValue) \(language.rawValue)"
    }
}

private let words = [
    Words(
        culture: .northernEuropean, language: .en,
        title: "Your citizens want beer", grows: "Hops grow on Kelpwall", note: "hops grow here"
    ),
    Words(
        culture: .northernEuropean, language: .de,
        title: "Deine Bürger wollen Bier", grows: "Hopfen wächst auf Kelpwall", note: "hier wächst Hopfen"
    ),
    Words(
        culture: .mediterranean, language: .en,
        title: "Your citizens want wine", grows: "Grapes grow on Kelpwall", note: "grapes grow here"
    ),
    Words(
        culture: .mediterranean, language: .de,
        title: "Deine Bürger wollen Wein", grows: "Trauben wachsen auf Kelpwall", note: "hier wachsen Trauben"
    ),
    Words(
        culture: .eastAsian, language: .en,
        title: "Your artisans want tea", grows: "Tea grows on Kelpwall", note: "tea grows here"
    ),
    Words(
        culture: .eastAsian, language: .de,
        title: "Deine Kunsthandwerker wollen Tee", grows: "Tee wächst auf Kelpwall", note: "hier wächst Tee"
    ),
    Words(
        culture: .middleEastern, language: .en,
        title: "Your craftsmen want coffee", grows: "Coffee grows on Kelpwall", note: "coffee grows here"
    ),
    Words(
        culture: .middleEastern, language: .de,
        title: "Deine Handwerker wollen Kaffee", grows: "Kaffee wächst auf Kelpwall", note: "hier wächst Kaffee"
    )
]

@Test("The wish and the island's note follow the culture's crop", arguments: words)
private func theCropsWords(_ words: Words) {
    Language.$scoped.withValue(words.language) {
        #expect(ShipsWords.wishTitle(words.culture) == words.title)
        #expect(ShipsWords.wishDetail(words.culture, island: "Kelpwall") == words.grows)
        #expect(ShipsWords.cropNote(words.culture) == words.note)
    }
}
