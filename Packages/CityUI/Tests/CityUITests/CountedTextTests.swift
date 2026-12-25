import Testing
@testable import CityCore
@testable import CityUI

// Good names and counted nouns agree with their number and, in German, their case.
// Spec: `localization`.

private func german<T>(_ body: () -> T) -> T {
    Language.$scoped.withValue(.de, operation: body)
}

@Test("a shortage names its good in the German dative")
func shortageNamesItsGoodInTheDative() {
    let issue = { (good: Good) in BuildingIssue.runningShort(good, intervals: 1, grace: 3) }
    #expect(german { InspectorViewModel.problemText(issue(.planks)) }.hasPrefix("Mangel an Brettern:"))
    #expect(german { InspectorViewModel.shortageLine(issue(.planks)) } == ["Mangel an Brettern: 1 von 3 Intervallen"])
    #expect(german { InspectorViewModel.problemText(issue(.food)) }.hasPrefix("Mangel an Nahrung:"))
    #expect(InspectorViewModel.shortageLine(issue(.planks)) == ["Short of planks: 1 of 3 intervals"])
}

@Test("a recipe counts one good in the singular, and its inputs in the dative")
func recipeAgreesWithItsCounts() throws {
    let sawmill = try #require(RecipeSummary(kind: .sawmill))
    let toolsmith = try #require(RecipeSummary(kind: .toolsmith))
    let teaHouse = try #require(RecipeSummary(kind: .teaHouse))
    let vineyard = try #require(RecipeSummary(kind: .vineyard))
    #expect(german { sawmill.spokenLabel } == "Macht 1 Brett aus 1 Holz")
    #expect(german { toolsmith.spokenLabel } == "Macht 2 Werkzeuge aus 1 Brett, 1 Eisen")
    #expect(german { teaHouse.spokenLabel } == "Macht 1 Tee aus 2 Teeblättern")
    #expect(sawmill.spokenLabel == "Makes 1 plank from 1 wood")
    #expect(toolsmith.spokenLabel == "Makes 2 tools from 1 plank, 1 iron")
    #expect(Good.tools.name(counting: 1) == "Tool")
    #expect(vineyard.spokenLabel == "Makes 1 grape")
}

@Test("scenario: a counted good takes its plural")
func germanCountsToolsAndLoaves() {
    german {
        #expect(Good.tools.name(counting: 1) == "Werkzeug")
        #expect(Good.bread.name(counting: 1) == "Brot")
        #expect(ChapterText.goal(.stock(.tools, 30), culture: nil) == "30 Werkzeuge im Lager")
        #expect(ChapterText.goal(.landedByShip(.bread, 20), culture: nil) == "Bringe 20 Brote per Schiff nach Hause")
        #expect(PlacementRejectionText.message(for: .insufficientMaterials([.tools: 2])).hasSuffix("noch 2 Werkzeuge"))
        #expect(PortHomeSection.amount(5, .tools) == "5 Werkzeuge")
        #expect([Good.tools.displayName, Good.bread.displayName] == ["Werkzeug", "Brot"])
    }
    #expect(Good.bread.name(counting: 20) == "Bread")
}

@MainActor
@Test("German orders and ship loads count their goods in the plural")
func germanOrdersCountTheirGoods() {
    german {
        let offer = boardSession([order(1, good: .tools, quantity: 24)])
        #expect(offer.ordersBoard.cards.first?.goodName == "Werkzeuge")
        offer.noteBannerEvents(in: [.orderOffered(order: 1, issuer: .crown)])
        #expect(offer.banner?.title == "Auftrag der Krone: 24 Werkzeuge")

        let filled = boardSession([order(1, good: .bread, quantity: 12, state: .fulfilled)])
        filled.noteBannerEvents(in: [.orderFulfilled(order: 1, reward: 540)])
        #expect(filled.banner?.title == "Auftrag erfüllt: 12 Brote")

        let editor = ManifestEditorModel(snapshot: offer.world.snapshot(), port: centerID(offer.world))
        #expect(editor.line(for: .loadUpTo(good: .bread, qty: 10)).hasSuffix(" 10 Brote"))
    }
}

@Test("one missing good is named in the singular")
func oneMissingGoodIsSingular() {
    let message = { PlacementRejectionText.message(for: .insufficientMaterials([.planks: 1])) }
    #expect(message() == "Needs 1 more plank")
    #expect(german(message).hasSuffix("noch 1 Brett"))
}

@MainActor
@Test("the placement bar counts one plank in the singular")
func placementBarCountsOnePlank() {
    let cost: [Good: GhostCost] = [.planks: GhostCost(need: 1, have: 4, status: .ok)]
    #expect(PlacementBarContent.materials(cost).map(\.text) == ["1 plank"])
    #expect(german { PlacementBarContent.materials(cost).map(\.text) } == ["1 Brett"])
}

@Test("one stopped workshop and one tree are singular")
func oneStoppedWorkshopAndOneTreeAreSingular() {
    let texts = { (count: Int) in
        [
            GameText.string("stats.producersStopped", count),
            GameText.string("stats.a11y.rowStopped", count),
            ToolStripText.inReachText(.lumberjackHut, count: count) ?? ""
        ]
    }
    #expect(german { texts(1) } == [
        "1 Betrieb angehalten: Ware staut sich", ", 1 Betrieb angehalten, Ware staut sich", "1 Baum in Reichweite"
    ])
    #expect(texts(1) == ["1 producer stopped: output stuck", ", 1 producer stopped, output stuck", "1 tree in reach"])
    #expect(german { texts(2) }.first == "2 Betriebe angehalten: Ware staut sich")
}
