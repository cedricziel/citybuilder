import Testing
@testable import CityCore
@testable import CityUI

// The sentences with a crop in them, per culture and language. Spec:
// `localization`.

private struct Words: Sendable, CustomTestStringConvertible {
    let culture: Culture
    let language: Language
    let question: String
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
        question: "They would become merchants, but there is no beer. "
            + "Hops don't grow here, but they do on Kelpwall, another island of yours.",
        gardens: ("Plant 2 hop gardens beside it", "Their hops go straight to the port."),
        home: ("Build a port and a brewery in Ashford", "The brewery turns hops into beer."),
        bring: "Bring the hops home",
        thanks: ("Merchants, thanks to your ship", "The first beer from Kelpwall's hops is here. A family has moved up.")
    ),
    Words(
        culture: .northernEuropean, language: .de,
        question: "Sie würden Kaufleute, aber es fehlt Bier. Hopfen wächst hier nicht, aber auf Kelpwall, einer deiner Inseln.",
        gardens: ("Lege daneben 2 Hopfengärten an", "Ihr Hopfen kommt direkt in den Hafen."),
        home: ("Baue Hafen und Brauerei in Ashford", "Die Brauerei macht aus Hopfen Bier."),
        bring: "Hol den Hopfen heim",
        thanks: ("Kaufleute, dank deinem Schiff", "Das erste Bier aus dem Hopfen von Kelpwall ist da. Eine Familie ist aufgestiegen.")
    ),
    Words(
        culture: .mediterranean, language: .en,
        question: "They would become patricians, but there is no wine. "
            + "Grapes don't grow here, but they do on Kelpwall, another island of yours.",
        gardens: ("Plant 2 vineyards beside it", "Their grapes go straight to the port."),
        home: ("Build a port and a winery in Ashford", "The winery turns grapes into wine."),
        bring: "Bring the grapes home",
        thanks: ("Patricians, thanks to your ship", "The first wine from Kelpwall's grapes is here. A family has moved up.")
    ),
    Words(
        culture: .mediterranean, language: .de,
        question: "Sie würden Patrizier, aber es fehlt Wein. Trauben wachsen hier nicht, aber auf Kelpwall, einer deiner Inseln.",
        gardens: ("Lege daneben 2 Weinberge an", "Ihre Trauben kommen direkt in den Hafen."),
        home: ("Baue Hafen und Kelterei in Ashford", "Die Kelterei macht aus Trauben Wein."),
        bring: "Hol die Trauben heim",
        thanks: ("Patrizier, dank deinem Schiff", "Der erste Wein aus den Trauben von Kelpwall ist da. Eine Familie ist aufgestiegen.")
    ),
    Words(
        culture: .eastAsian, language: .en,
        question: "They would become scholars, but there is no tea. "
            + "Tea doesn't grow here, but it does on Kelpwall, another island of yours.",
        gardens: ("Plant 2 tea gardens beside it", "Their tea leaves go straight to the port."),
        home: ("Build a port and a tea house in Ashford", "The tea house turns tea leaves into tea."),
        bring: "Bring the tea leaves home",
        thanks: ("Scholars, thanks to your ship", "The first tea from Kelpwall's tea leaves is here. A family has moved up.")
    ),
    Words(
        culture: .eastAsian, language: .de,
        question: "Sie würden Gelehrte, aber es fehlt Tee. Tee wächst hier nicht, aber auf Kelpwall, einer deiner Inseln.",
        gardens: ("Lege daneben 2 Teegärten an", "Ihre Teeblätter kommen direkt in den Hafen."),
        home: ("Baue Hafen und Teehaus in Ashford", "Das Teehaus macht aus Teeblättern Tee."),
        bring: "Hol die Teeblätter heim",
        thanks: ("Gelehrte, dank deinem Schiff", "Der erste Tee aus den Teeblättern von Kelpwall ist da. Eine Familie ist aufgestiegen.")
    ),
    Words(
        culture: .middleEastern, language: .en,
        question: "They would become merchants, but there is no coffee. "
            + "Coffee doesn't grow here, but it does on Kelpwall, another island of yours.",
        gardens: ("Plant 2 coffee groves beside it", "Their coffee cherries go straight to the port."),
        home: ("Build a port and a roastery in Ashford", "The roastery turns coffee cherries into coffee."),
        bring: "Bring the coffee cherries home",
        thanks: (
            "Merchants, thanks to your ship",
            "The first coffee from Kelpwall's coffee cherries is here. A family has moved up."
        )
    ),
    Words(
        culture: .middleEastern, language: .de,
        question: "Sie würden Kaufleute, aber es fehlt Kaffee. Kaffee wächst hier nicht, aber auf Kelpwall, einer deiner Inseln.",
        gardens: ("Lege daneben 2 Kaffeehaine an", "Ihre Kaffeekirschen kommen direkt in den Hafen."),
        home: ("Baue Hafen und Rösterei in Ashford", "Die Rösterei macht aus Kaffeekirschen Kaffee."),
        bring: "Hol die Kaffeekirschen heim",
        thanks: (
            "Kaufleute, dank deinem Schiff",
            "Der erste Kaffee aus den Kaffeekirschen von Kelpwall ist da. Eine Familie ist aufgestiegen."
        )
    )
]

@MainActor
struct SailingWordsTests {
    @Test("each culture's words", arguments: cards)
    private func cultures(words: Words) {
        Language.$scoped.withValue(words.language) {
            let culture = words.culture
            #expect(SailingWords.question(culture, island: "Kelpwall") == words.question)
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
            #expect(GuideCard.sailing(card).title == "Segel setzen")
            #expect(GuideCard.sailing(card).collapsedText == "Segel setzen 0/4")
            #expect(GuideCard.sailing(card).spokenCollapsed == "Segel setzen, 0 von 4 erledigt")
            #expect(GuideCard.sailing(card).hideLabel == "Segelschritte ausblenden")
            #expect(GameText.string("sailing.question.title") == "Eine Familie will aufsteigen")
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
