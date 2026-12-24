import Testing
@testable import CityCore
@testable import CityUI

// Counted nouns and verbs agree in both languages. Spec: `localization`.

@MainActor
struct BringHomeGermanTests {
    @Test("the callout in German")
    func callout() throws {
        try Language.$scoped.withValue(.de) {
            let town = PortTown()
            town.store(12, .hops)
            let section = try #require(town.open())
            #expect(section.heading == "Nach \(town.homeName) bringen")
            #expect(section.place == "\(town.colonyName), deine Insel")
            #expect(section.main?.title == "Hopfen heimholen")
            #expect(section.main?.waiting == "12 warten")
        }
    }

    @Test("one unit waits, several wait")
    func waiting() {
        #expect(GameText.string("home.waiting", 1, in: .de) == "1 wartet")
        #expect(GameText.string("home.waiting", 2, in: .de) == "2 warten")
        #expect(GameText.string("home.waiting", 1, in: .en) == "1 waiting")
    }

    @Test("the verb agrees with the good")
    func verbs() {
        #expect(PortHomeSection.sails([.hops], to: "Ashford") == "Hops sail to Ashford")
        #expect(PortHomeSection.sails([.wood], to: "Ashford") == "Wood sails to Ashford")
        #expect(PortHomeSection.sails([.hops, .wood], to: "Ashford") == "Hops and wood sail to Ashford")
        Language.$scoped.withValue(.de) {
            #expect(PortHomeSection.sails([.hops], to: "Ashford") == "Hopfen segelt nach Ashford")
            #expect(PortHomeSection.sails([.grapes], to: "Ashford") == "Trauben segeln nach Ashford")
            #expect(PortHomeSection.sails([.hops, .wood], to: "Ashford") == "Hopfen und Holz segeln nach Ashford")
        }
    }

    @Test("one hop is not one hops")
    func oneHop() {
        #expect(PortHomeSection.amount(1, .hops) == "1 hop")
        #expect(PortHomeSection.amount(40, .hops) == "40 hops")
        Language.$scoped.withValue(.de) {
            #expect(PortHomeSection.amount(1, .planks) == "1 Brett")
            #expect(PortHomeSection.amount(2, .planks) == "2 Bretter")
        }
    }

    @Test("the banner in German")
    func banner() {
        Language.$scoped.withValue(.de) {
            #expect(RouteBanner.title(good: .hops) == "Hopfen ist unterwegs")
            #expect(RouteBanner.title(good: .grapes) == "Trauben sind unterwegs")
            #expect(RouteBanner.arrivalText(good: .hops, from: "Kelpwall", to: "Ashford", ticks: 200)
                == "Dein Schiff bringt Hopfen von Kelpwall nach Ashford, immer wieder. "
                + "Die erste Ladung ist in etwa 20 Sekunden da. Zum Stoppen tippst du auf den Hafen.")
        }
    }
}
