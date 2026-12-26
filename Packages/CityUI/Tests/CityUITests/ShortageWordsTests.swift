import Testing
@testable import CityCore
@testable import CityUI

// The words of an island game's missing luxury, in both languages and all four
// cultures. CityCore's tests say when each case comes.

struct ShortageWordsTests {
    private static func supply(_ source: LuxurySupply.Source, soldOutUntil season: Season? = .spring) -> LuxurySupply {
        LuxurySupply(soldOutUntil: season, source: source)
    }

    private static func reason(_ source: LuxurySupply.Source, _ culture: Culture = .northernEuropean, in language: Language) -> String {
        ShortageWords.reason(supply(source), culture: culture, in: language) { _ in "Kelpwall" }
    }

    @Test("the reason says until when the market is sold out, and where the crop is")
    func english() {
        #expect(Self.reason(.grows(on: 1), in: .en) == "The market is sold out until spring. Hops grow on Kelpwall.")
        #expect(Self.reason(.waits(units: 12, on: 1), in: .en)
            == "The market is sold out until spring. 12 hops wait on Kelpwall, and your ship has no route.")
        #expect(Self.reason(.waits(units: 1, on: 1), in: .en)
            == "The market is sold out until spring. 1 hop waits on Kelpwall, and your ship has no route.")
        #expect(Self.reason(.tooLittle(from: 1), in: .en)
            == "The market is sold out until spring. What your ship brings is not enough.")
        #expect(Self.reason(.nowhere, in: .en) == "The market is sold out until spring. Hops grow on none of your islands.")
        #expect(Self.reason(.onTheWay, in: .en) == "The market is sold out until spring.")
    }

    @Test("the reason in German")
    func german() {
        #expect(Self.reason(.grows(on: 1), in: .de)
            == "Der Markt ist bis zum Frühling ausverkauft. Hopfen wächst auf Kelpwall.")
        #expect(Self.reason(.waits(units: 12, on: 1), in: .de).hasSuffix(
            "Auf Kelpwall warten 12 Hopfen, und dein Schiff hat keine Route."
        ))
        #expect(Self.reason(.tooLittle(from: 1), in: .de).hasSuffix("Was dein Schiff bringt, reicht nicht."))
        #expect(Self.reason(.nowhere, in: .de).hasSuffix("Auf keiner deiner Inseln wächst Hopfen."))
        #expect(ShortageWords.lead(.northernEuropean, in: .de) == "Zum Aufstieg fehlt nur Bier.")
    }

    @Test("a market with some left is all there is to say")
    func marketFirst() {
        for source in [LuxurySupply.Source.grows(on: 1), .nowhere, .onTheWay] {
            let supply = Self.supply(source, soldOutUntil: nil)
            #expect(ShortageWords.reason(supply, culture: .northernEuropean, in: .en) { _ in "" } == "The market still has beer.")
            #expect(ShortageWords.reason(supply, culture: .northernEuropean, in: .de) { _ in "" } == "Der Markt hat noch Bier.")
        }
    }

    @Test("the banner says what happened and what to do")
    func banner() {
        func text(_ source: LuxurySupply.Source, _ season: Season?, _ language: Language) -> String {
            ShortageWords.banner(Self.supply(source, soldOutUntil: season), culture: .northernEuropean, in: language) { _ in "Kelpwall" }
        }
        #expect(text(.grows(on: 1), .spring, .en) == "There is no beer left. A ship can bring hops from Kelpwall.")
        #expect(text(.grows(on: 1), .spring, .de) == "Es gibt kein Bier mehr. Ein Schiff kann Hopfen von Kelpwall holen.")
        // While the market still has some, "no beer left" would be untrue.
        #expect(text(.grows(on: 1), nil, .en) == "Your stores have no beer. A ship can bring hops from Kelpwall.")
        #expect(text(.grows(on: 1), nil, .de) == "In deinen Lagern ist kein Bier. Ein Schiff kann Hopfen von Kelpwall holen.")
        #expect(text(.nowhere, .spring, .en) == "There is no beer left. The market has more in spring.")
        #expect(text(.nowhere, .spring, .de) == "Es gibt kein Bier mehr. Im Frühling hat der Markt neues.")
        #expect(text(.nowhere, nil, .en) == "Your stores have no beer. The market still has some.")
        #expect(text(.nowhere, nil, .de) == "In deinen Lagern ist kein Bier. Der Markt hat noch welches.")
    }

    @Test("the market compares its sales with what the town drinks")
    func marketLine() {
        #expect(ShortageWords.drinks(sells: 3, drinks: 6, culture: .northernEuropean, in: .en)
            == "3 each season. Your merchants drink up to 6.")
        #expect(ShortageWords.drinks(sells: 3, drinks: 6, culture: .northernEuropean, in: .de)
            == "3 je Jahreszeit. Deine Kaufleute trinken bis zu 6.")
        #expect(ShortageWords.drinks(sells: 3, drinks: 6, culture: .eastAsian, in: .de)
            == "3 je Jahreszeit. Deine Gelehrten trinken bis zu 6.")
    }

    @Test("every culture has every sentence in both languages")
    func allCultures() {
        let sources: [LuxurySupply.Source] = [
            .grows(on: 1), .waits(units: 1, on: 1), .waits(units: 12, on: 1), .tooLittle(from: 1), .onTheWay, .nowhere
        ]
        for culture in Culture.allCases {
            for language in [Language.en, .de] {
                var texts = [
                    ShortageWords.lead(culture, in: language),
                    ShortageWords.drinks(sells: 3, drinks: 6, culture: culture, in: language)
                ]
                for source in sources {
                    for season in [Season.spring, nil] {
                        let supply = Self.supply(source, soldOutUntil: season)
                        texts.append(ShortageWords.reason(supply, culture: culture, in: language) { _ in "Kelpwall" })
                        texts.append(ShortageWords.banner(supply, culture: culture, in: language) { _ in "Kelpwall" })
                    }
                }
                for text in texts {
                    #expect(!text.contains("shortage.") && !text.contains("lostLuxury.") && !text.contains("%"), "\(text)")
                }
            }
        }
    }
}
