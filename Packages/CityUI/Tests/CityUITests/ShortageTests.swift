import Testing
@testable import CityCore
@testable import CityUI

// Spec: `platform-shells` / The game says why a family moved back down, The
// house card says why the luxury is missing, The market compares what it sells
// with what the town drinks, Research counts the residents for the next age.

/// An island game's town at home that has everything but beer.
@MainActor
struct DryTown {
    static let houseSpot = TileCoordinate(x: 17, y: 5)
    static let centerSpot = TileCoordinate(x: 17, y: 8)

    let town = PortTown.islandGame()
    let house: EntityID

    init(soldOut: Bool = true) {
        town.addHomeStore()
        house = town.addCitizens(at: Self.houseSpot, isFed: true)
        if soldOut { sellOut() }
    }

    var session: GameSession {
        town.session
    }

    var center: EntityID {
        town.id(at: Self.centerSpot)
    }

    /// The season after today's, as a sentence names it.
    var nextSeason: String {
        GameText.string(session.world.date.season.next.nameKey).lowercased()
    }

    func sellOut() {
        let left = session.world.marketLeft(.beer, .bought)
        session.world.market.record(left, of: .beer, .bought)
    }

    func growNoHops() {
        for index in session.world.islands.indices {
            session.world.islands[index].climate = .tropical
        }
    }

    func card() -> InspectorViewModel {
        session.selectedTile = Self.houseSpot
        return session.inspector
    }

    /// Reports the fall and runs until the banner is up.
    func fall() {
        session.noteSailingEvents(in: [.familyLostLuxury(house: house)])
        town.step()
    }

    @discardableResult
    func addMerchants(at x: Int) -> EntityID {
        let house = town.addCitizens(at: TileCoordinate(x: x, y: 5))
        session.world.populations[house]?.tier = .merchants
        return house
    }
}

@MainActor
struct ShortageCardTests {
    @Test("scenario: the card names the season and the island")
    func seasonAndIsland() throws {
        let dry = DryTown()
        let card = dry.card()
        let note = try #require(card.shortage)
        #expect(note.lead == "Only beer is missing to move up.")
        #expect(note.reason == "The market is sold out until \(dry.nextSeason). Hops grow on \(dry.town.colonyName).")
        #expect(note.action == .show(dry.town.colonyIsland, name: dry.town.colonyName))
        #expect(!card.frontLines.contains { $0.hasPrefix("Next:") || $0.contains("more tax") })
        #expect(card.hasControls)
    }

    @Test("scenario: beer in the market comes first")
    func marketFirst() throws {
        let dry = DryTown(soldOut: false)
        let note = try #require(dry.card().shortage)
        #expect(note.reason == "The market still has beer.")
        #expect(note.action == .market(dry.center))
        #expect(note.action?.title == "Go to the market")
    }

    @Test("scenario: one line about beer")
    func oneLine() throws {
        let dry = DryTown()
        // The town has asked for beer, so its cards name the tax.
        let island = dry.town.homeIsland
        dry.session.world.islandGame?.askedFrom = island
        dry.town.step(1)
        let population = try #require(dry.session.world.populations[dry.house])
        dry.session.selectedTile = DryTown.houseSpot
        // Without the reason this card would say what beer brings in tax.
        #expect(!InspectorViewModel.luxuryLine(population, house: dry.house, in: dry.session.snapshot).isEmpty)
        #expect(!dry.card().frontLines.contains { $0.contains("tax") })
    }

    @Test("scenario: the reason outlasts the fall")
    func outlastsTheFall() throws {
        let dry = DryTown()
        dry.session.world.populations[dry.house]?.tier = .merchants
        for good in HouseTier.merchants.needs(in: dry.session.world.culture) where good != .beer {
            dry.session.world.populations[dry.house]?.addStock(good, amount: 200)
        }
        dry.town.step(Int(HousePopulation.consumptionIntervalTicks))
        dry.sellOut()
        #expect(dry.card().shortage != nil)
        for _ in 0 ..< 10 where dry.session.world.populations[dry.house]?.tier == .merchants {
            dry.town.step(Int(HousePopulation.consumptionIntervalTicks))
        }
        #expect(dry.session.world.populations[dry.house]?.tier == .citizens)
        #expect(try #require(dry.card().shortage).lead != nil)
    }

    @Test("scenario: hops that wait are counted")
    func waitingHops() throws {
        let dry = DryTown()
        dry.town.store(12, .hops)
        let note = try #require(dry.card().shortage)
        #expect(note.reason.hasSuffix("12 hops wait on \(dry.town.colonyName), and your ship has no route."))
    }

    @Test("scenario: a ship that brings too little is named")
    func tooLittle() throws {
        let dry = DryTown()
        dry.town.store(12, .hops)
        dry.town.bring(.hops)
        let colony = dry.town.colonyIsland
        dry.session.world.islandGame?.luxuryFrom = colony
        let note = try #require(dry.card().shortage)
        #expect(note.reason.hasSuffix("What your ship brings is not enough."))
        #expect(note.action == .show(dry.town.colonyIsland, name: dry.town.colonyName))
    }

    @Test("without an island there is no button")
    func nowhere() throws {
        let dry = DryTown()
        dry.growNoHops()
        let note = try #require(dry.card().shortage)
        #expect(note.reason.hasSuffix("Hops grow on none of your islands."))
        #expect(note.action == nil)
    }

    @Test("a merchant house shows its shortage and then the reason")
    func merchants() throws {
        let dry = DryTown()
        dry.session.world.populations[dry.house]?.tier = .merchants
        for good in HouseTier.merchants.needs(in: dry.session.world.culture) where good != .beer {
            dry.session.world.populations[dry.house]?.addStock(good, amount: 60)
        }
        dry.session.world.populations[dry.house]?.setShort(.beer, true)
        dry.town.step()
        let note = try #require(dry.card().shortage)
        #expect(note.lead == nil)
    }

    @Test("a house that lacks nothing has no reason")
    func nothingMissing() {
        let dry = DryTown()
        dry.town.store(10, .beer, in: dry.center)
        #expect(dry.card().shortage == nil)
    }

    @Test("the button goes to the island and starts the Set sail steps")
    func showsTheIsland() throws {
        let dry = DryTown()
        let action = try #require(dry.card().shortage?.action)
        dry.session.follow(action, animated: false)
        #expect(dry.session.sailingCard != nil)
        #expect(dry.town.centre.x < 12, "the camera is on the colony")
    }
}

@MainActor
struct LostLuxuryBannerTests {
    @Test("scenario: the banner names the way out")
    func wayOut() throws {
        let dry = DryTown()
        dry.fall()
        let note = try #require(dry.session.shownNote)
        #expect(note.title == "A family moved back down")
        #expect(note.text == "There is no beer left. A ship can bring hops from \(dry.town.colonyName).")
        #expect(note.action == "Show me \(dry.town.colonyName)")
        #expect(note.dismiss == nil)
        #expect(note.hasCross)
        #expect(note.isActionPrimary, "the one thing the banner wants done")
        #expect(!dry.session.isPaused)
        dry.session.dismissNote()
        #expect(dry.session.shownNote == nil)
    }

    /// With an island that grows the crop, the way out is the ship; only the house's card names the market.
    @Test("The banner names the ship while the market still has beer")
    func shipWhileTheMarketHasSome() throws {
        let dry = DryTown(soldOut: false)
        dry.fall()
        let note = try #require(dry.session.shownNote)
        #expect(note.text == "Your stores have no beer. A ship can bring hops from \(dry.town.colonyName).")
        #expect(note.action == "Show me \(dry.town.colonyName)")
    }

    @Test("scenario: the banner leads to the ship")
    func leadsToTheShip() {
        let dry = DryTown()
        dry.fall()
        dry.session.acceptNote(animated: false)
        #expect(dry.session.sailingCard != nil)
        #expect(dry.town.centre.x < 12)
    }

    @Test("scenario: without an island the banner leads to the market")
    func leadsToTheMarket() throws {
        let dry = DryTown()
        dry.growNoHops()
        dry.fall()
        let note = try #require(dry.session.shownNote)
        #expect(note.text == "There is no beer left. The market has more in \(dry.nextSeason).")
        #expect(note.action == "Go to the market")
        dry.session.acceptNote(animated: false)
        #expect(dry.session.marketVisit?.townCenter == dry.center)
        #expect(dry.session.marketVisit?.openGood == .beer)
    }

    @Test("scenario: without an island a market with beer is named")
    func marketWithBeer() throws {
        let dry = DryTown(soldOut: false)
        dry.growNoHops()
        dry.fall()
        let note = try #require(dry.session.shownNote)
        #expect(note.text == "Your stores have no beer. The market still has some.")
    }

    @Test("scenario: beer bought under a panel silences the banner", arguments: [true, false])
    func silencedByAStock(atHome: Bool) {
        let dry = DryTown()
        dry.session.isUnderSheet = true
        dry.fall()
        dry.town.store(1, .beer, in: atHome ? dry.center : dry.town.colonyPort)
        dry.session.isUnderSheet = false
        dry.town.step()
        #expect(dry.session.shownNote == nil, "the banner would say the stores have no beer")
    }

    /// The houses take what is bought at once, so the store is empty again, and later they move up and
    /// drink it (#809).
    @Test("scenario: beer the houses took at once silences the banner", arguments: 0 ..< 3, [0, 100])
    func silencedByThePantry(fallen: Int, ticksLater: Int) {
        let dry = DryTown()
        let houses = [dry.house] + [19, 21].map { dry.town.addCitizens(at: TileCoordinate(x: $0, y: 5), isFed: true) }
        // A house that fell back has lost residents, so it takes the beer and keeps it.
        for house in houses {
            dry.session.world.populations[house]?.population -= 2
        }
        dry.session.isUnderSheet = true
        dry.session.noteSailingEvents(in: [.familyLostLuxury(house: houses[fallen])])
        dry.town.step()
        dry.town.store(3, .beer, in: dry.center)
        for _ in 0 ..< 2 + ticksLater {
            dry.town.step()
        }
        #expect(!dry.session.world.storesHoldLuxury, "the houses took it all")
        dry.session.isUnderSheet = false
        dry.town.step()
        #expect(dry.session.shownNote?.title != "A family moved back down", "the banner would say there is no beer left")
    }

    @Test("a banner a panel held back shows once the panel is closed")
    func shownAfterThePanel() {
        let dry = DryTown()
        dry.session.isUnderSheet = true
        dry.fall()
        #expect(dry.session.shownNote == nil)
        dry.session.isUnderSheet = false
        dry.town.step()
        #expect(dry.session.shownNote?.title == "A family moved back down")
    }

    @Test("scenario: a route set up meanwhile silences the banner")
    func silencedByARoute() {
        let dry = DryTown()
        dry.session.noteSailingEvents(in: [.familyLostLuxury(house: dry.house)])
        dry.town.store(12, .hops)
        dry.town.bring(.hops)
        dry.session.selectedTile = nil
        dry.town.step()
        #expect(dry.session.shownNote == nil)
    }
}

@MainActor
struct ShortageMarketAndResearchTests {
    private func marketLine(_ dry: DryTown) -> String? {
        dry.session.selectedTile = DryTown.centerSpot
        return dry.session.townMarket?.thirst?.line
    }

    @Test("scenario: the market compares what the merchants drink")
    func oneHouse() {
        let dry = DryTown()
        dry.addMerchants(at: 19)
        #expect(marketLine(dry) == "3 each season. Your merchants drink up to 6.")
        #expect(dry.session.townMarket?.thirst?.good == .beer)
    }

    @Test("scenario: the line follows the age")
    func followsTheAge() {
        let dry = DryTown()
        dry.session.world.age = .renaissance
        for x in [19, 21, 23, 25] {
            dry.addMerchants(at: x)
        }
        #expect(marketLine(dry) == "10 each season. Your merchants drink up to 24.")
    }

    @Test("scenario: no merchants drink nothing")
    func noMerchants() {
        #expect(marketLine(DryTown()) == nil)
    }

    private func steamPower(in age: Age, merchants: UInt32) throws -> ResearchPanelModel.Row {
        let dry = DryTown()
        let house = dry.addMerchants(at: 19)
        dry.session.world.populations[house]?.population = merchants
        dry.session.world.age = age
        dry.session.world.research = ResearchState(researched: [.printingPress])
        return try #require(ResearchPanelModel(world: dry.session.world).rows.first { $0.tech == .steamPower })
    }

    @Test("scenario: the count stands next to the need")
    func countNextToNeed() throws {
        #expect(try steamPower(in: .renaissance, merchants: 23).prerequisites == "Printing Press, 40 merchants (you have 23)")
    }

    @Test("the next age's count is bold, on a row that nothing fades")
    func countStandsOut() throws {
        let row = try steamPower(in: .renaissance, merchants: 23)
        let line = row.requiresLine
        let bold = line.runs.filter { $0.inlinePresentationIntent == .stronglyEmphasized }
        #expect(bold.map { String(line[$0.range].characters) } == ["(you have 23)"])
        #expect(row.state == .locked)
        #expect(!row.isButton, "a disabled button would fade the line")
    }

    @Test("scenario: later ages show no count")
    func laterAges() throws {
        let row = try steamPower(in: .medieval, merchants: 12)
        #expect(row.prerequisites == "Printing Press, 40 merchants")
        #expect(row.requiresLine.runs.allSatisfy { $0.inlinePresentationIntent == nil })
        #expect(row.isButton)
    }
}
