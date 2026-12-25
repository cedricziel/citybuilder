import Testing
@testable import CityCore
@testable import CityUI

// The sentences with a crop in them, per culture and language. Spec:
// `localization`.

private struct Words: Sendable, CustomTestStringConvertible {
    let culture: Culture
    let language: Language
    let question: (title: String, text: String)
    let gardens: (title: String, why: String)
    let home: (title: String, why: String)
    let bring: String
    let thanks: (title: String, text: String)

    var testDescription: String {
        "\(culture.rawValue) \(language.rawValue)"
    }
}

private let cards = [
    Words(
        culture: .northernEuropean, language: .en,
        question: (
            "Your first citizens want beer",
            "With beer they pay more tax, and later they can move up. "
                + "Hops don't grow here, but they do on Kelpwall, another island of yours."
        ),
        gardens: ("Plant 2 hop gardens beside it", "Their hops go straight to the port."),
        home: ("Build a port and a brewery in Ashford", "The brewery turns hops into beer."),
        bring: "Bring the hops home",
        thanks: ("Beer, thanks to your ship", "The first beer from Kelpwall's hops is here. This family now pays more tax.")
    ),
    Words(
        culture: .northernEuropean, language: .de,
        question: (
            "Deine ersten Bürger wollen Bier",
            "Mit Bier zahlen sie mehr Steuern und können später aufsteigen. "
                + "Hopfen wächst hier nicht, aber auf Kelpwall, einer deiner Inseln."
        ),
        gardens: ("Lege daneben 2 Hopfengärten an", "Ihr Hopfen kommt direkt in den Hafen."),
        home: ("Baue Hafen und Brauerei in Ashford", "Die Brauerei macht aus Hopfen Bier."),
        bring: "Hol den Hopfen heim",
        thanks: ("Bier, dank deinem Schiff", "Das erste Bier aus dem Hopfen von Kelpwall ist da. Diese Familie zahlt jetzt mehr Steuern.")
    ),
    Words(
        culture: .mediterranean, language: .en,
        question: (
            "Your first citizens want wine",
            "With wine they pay more tax, and later they can move up. "
                + "Grapes don't grow here, but they do on Kelpwall, another island of yours."
        ),
        gardens: ("Plant 2 vineyards beside it", "Their grapes go straight to the port."),
        home: ("Build a port and a winery in Ashford", "The winery turns grapes into wine."),
        bring: "Bring the grapes home",
        thanks: ("Wine, thanks to your ship", "The first wine from Kelpwall's grapes is here. This family now pays more tax.")
    ),
    Words(
        culture: .mediterranean, language: .de,
        question: (
            "Deine ersten Bürger wollen Wein",
            "Mit Wein zahlen sie mehr Steuern und können später aufsteigen. "
                + "Trauben wachsen hier nicht, aber auf Kelpwall, einer deiner Inseln."
        ),
        gardens: ("Lege daneben 2 Weinberge an", "Ihre Trauben kommen direkt in den Hafen."),
        home: ("Baue Hafen und Kelterei in Ashford", "Die Kelterei macht aus Trauben Wein."),
        bring: "Hol die Trauben heim",
        thanks: ("Wein, dank deinem Schiff", "Der erste Wein aus den Trauben von Kelpwall ist da. Diese Familie zahlt jetzt mehr Steuern.")
    ),
    Words(
        culture: .eastAsian, language: .en,
        question: (
            "Your first artisans want tea",
            "With tea they pay more tax, and later they can move up. "
                + "Tea doesn't grow here, but it does on Kelpwall, another island of yours."
        ),
        gardens: ("Plant 2 tea gardens beside it", "Their tea leaves go straight to the port."),
        home: ("Build a port and a tea house in Ashford", "The tea house turns tea leaves into tea."),
        bring: "Bring the tea leaves home",
        thanks: ("Tea, thanks to your ship", "The first tea from Kelpwall's tea leaves is here. This family now pays more tax.")
    ),
    Words(
        culture: .eastAsian, language: .de,
        question: (
            "Deine ersten Kunsthandwerker wollen Tee",
            "Mit Tee zahlen sie mehr Steuern und können später aufsteigen. "
                + "Tee wächst hier nicht, aber auf Kelpwall, einer deiner Inseln."
        ),
        gardens: ("Lege daneben 2 Teegärten an", "Ihre Teeblätter kommen direkt in den Hafen."),
        home: ("Baue Hafen und Teehaus in Ashford", "Das Teehaus macht aus Teeblättern Tee."),
        bring: "Hol die Teeblätter heim",
        thanks: (
            "Tee, dank deinem Schiff",
            "Der erste Tee aus den Teeblättern von Kelpwall ist da. Diese Familie zahlt jetzt mehr Steuern."
        )
    ),
    Words(
        culture: .middleEastern, language: .en,
        question: (
            "Your first craftsmen want coffee",
            "With coffee they pay more tax, and later they can move up. "
                + "Coffee doesn't grow here, but it does on Kelpwall, another island of yours."
        ),
        gardens: ("Plant 2 coffee groves beside it", "Their coffee cherries go straight to the port."),
        home: ("Build a port and a roastery in Ashford", "The roastery turns coffee cherries into coffee."),
        bring: "Bring the coffee cherries home",
        thanks: (
            "Coffee, thanks to your ship",
            "The first coffee from Kelpwall's coffee cherries is here. This family now pays more tax."
        )
    ),
    Words(
        culture: .middleEastern, language: .de,
        question: (
            "Deine ersten Handwerker wollen Kaffee",
            "Mit Kaffee zahlen sie mehr Steuern und können später aufsteigen. "
                + "Kaffee wächst hier nicht, aber auf Kelpwall, einer deiner Inseln."
        ),
        gardens: ("Lege daneben 2 Kaffeehaine an", "Ihre Kaffeekirschen kommen direkt in den Hafen."),
        home: ("Baue Hafen und Rösterei in Ashford", "Die Rösterei macht aus Kaffeekirschen Kaffee."),
        bring: "Hol die Kaffeekirschen heim",
        thanks: (
            "Kaffee, dank deinem Schiff",
            "Der erste Kaffee aus den Kaffeekirschen von Kelpwall ist da. Diese Familie zahlt jetzt mehr Steuern."
        )
    )
]

@MainActor
struct SailingWordsTests {
    @Test("each culture's words", arguments: cards)
    private func cultures(words: Words) {
        Language.$scoped.withValue(words.language) {
            let culture = words.culture
            #expect(SailingWords.questionTitle(culture) == words.question.title)
            #expect(SailingWords.question(culture, island: "Kelpwall") == words.question.text)
            let card = SailingCard(
                chain: culture.luxuryChain, islandName: "Kelpwall", homeName: "Ashford", met: []
            )
            let rows = card.rows(idiom: .phone)
            #expect(rows.count == 4)
            #expect(rows.dropFirst().first?.title == words.gardens.title)
            #expect(rows.dropFirst().first?.reason == words.gardens.why)
            #expect(rows.dropFirst(2).first?.title == words.home.title)
            #expect(rows.dropFirst(2).first?.reason == words.home.why)
            #expect(rows.last?.title == words.bring)
            #expect(SailingWords.thanksTitle(culture) == words.thanks.title)
            #expect(SailingWords.thanks(culture, island: "Kelpwall") == words.thanks.text)
        }
    }

    @Test("the card, its buttons and the idle ship in German")
    func german() {
        Language.$scoped.withValue(.de) {
            let card = SailingCard(chain: Culture.northernEuropean.luxuryChain, islandName: "Kelpwall", homeName: "Ashford", met: [])
            let rows = card.rows(idiom: .phone)
            #expect(rows.first?.title == "Baue einen Hafen auf Kelpwall")
            #expect(rows.first?.reason == "Dort werden Schiffe be- und entladen.")
            #expect(rows.last?.reason == "Tippe auf den Hafen von Kelpwall.")
            #expect(card.rows(idiom: .mac).last?.reason == "Klicke auf den Hafen von Kelpwall.")
            #expect(card.rows(idiom: .tv).last?.reason == "Wähle den Hafen von Kelpwall.")
            let waiting = SailingCard(chain: card.chain, islandName: "Kelpwall", homeName: "Ashford", met: [], research: .cultivation)
            #expect(waiting.rows(idiom: .phone).dropFirst().first?.reason == "Erforsche zuerst Ackerbau.")
            #expect(GuideCard.sailing(card).title == "Segel setzen")
            #expect(GuideCard.sailing(card).collapsedText == "Segel setzen 0/4")
            #expect(GuideCard.sailing(card).spokenCollapsed == "Segel setzen, 0 von 4 erledigt")
            #expect(GuideCard.sailing(card).hideLabel == "Segelschritte ausblenden")
            #expect(GameText.string("sailing.question.show", "Kelpwall") == "Kelpwall zeigen")
            #expect(GameText.string("sailing.question.notNow") == "Nicht jetzt")
            #expect(GameText.string("sailing.thanks.button") == "Zum Haus")
            #expect(GameText.string("sailing.idle.title") == "Dein Schiff liegt noch vor Anker")
            #expect(SailingWords.idle(island: "Kelpwall", stock: [.wood: 40, .planks: 20])
                == "Auf Kelpwall warten Waren: 40 Holz, 20 Bretter.")
            #expect(SailingWords.idle(island: "Kelpwall", stock: [:]) == "Es kann Waren von Kelpwall heimholen.")
            #expect(GameText.string("sailing.idle.button") == "Schiffe & Inseln")
        }
    }
}
