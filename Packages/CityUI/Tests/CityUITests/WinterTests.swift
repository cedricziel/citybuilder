import Testing
@testable import CityCore
@testable import CityUI

// Spec: `platform-shells` / A note warns of a hungry winter, A hungry house names winter.

/// One island with a town center and houses of 6 citizens above a road, and farms below it.
@MainActor
private struct WinterTown {
    let town = PortTown(homePort: false, colonyPort: false, ship: false)
    private(set) var houses: [EntityID] = []

    var session: GameSession {
        town.session
    }

    init(farms: Int = 3, houseCount: Int = 3) {
        session.world.calendar = CalendarState(startYear: 1200, isActive: true)
        for x in 16 ... 24 {
            town.add(.road, at: TileCoordinate(x: x, y: 7))
        }
        town.inject(.townCenter, at: TileCoordinate(x: 22, y: 4))
        for index in 0 ..< houseCount {
            let house = town.addCitizens(at: TileCoordinate(x: 16 + index * 2, y: index < 3 ? 5 : 10))
            houses.append(house)
        }
        for index in 0 ..< farms {
            town.inject(.farm, at: TileCoordinate(x: 16 + index * 2, y: 8))
        }
    }

    /// Runs into the first tick of `season` of the second year.
    func begin(_ season: Season) {
        session.world.tickCount = CalendarState.ticksPerYear + UInt64(season.rawValue) * CalendarState.ticksPerSeason - 1
        session.step()
    }

    /// Kept seasons of the first year, as the statistics hold them.
    func remember(autumn: Int, winter: Int) {
        session.world.statistics.seasons = [(Season.autumn, autumn), (Season.winter, winter)].map { season, residents in
            var record = SeasonStatistics()
            record.season = season.rawValue
            record.residents = [.citizens: residents]
            return record
        }
    }

    /// The problem on the first house's card, with its food missing since `intervals` meals.
    func hungryCardText(intervals: Int = 1) -> String? {
        let issue = BuildingIssue.runningShort(.food, intervals: intervals, grace: 3)
        guard let house = session.world.buildings[houses[0]] else { return nil }
        return InspectorViewModel.problemText(issue, blamesWinter: session.world.blamesWinter(house))
    }
}

@MainActor
struct WinterNoteTests {
    @Test("scenario: the first winter with people")
    func firstWinter() throws {
        let town = WinterTown()
        town.begin(.autumn)
        let note = try #require(town.session.shownNote)
        #expect(note.title == "Winter is coming")
        #expect(note.text == "Farms give half as much in winter. Your 3 farms will feed about 7 people, "
            + "and you have 18. Build more farms, or buy food now.")
        #expect(note.action == "Build a farm")
        #expect(note.hasCross)
        #expect(!town.session.isPaused)
    }

    @Test("scenario: Build a farm shows the town the card is about")
    func buildAFarmShowsTheTown() throws {
        let town = WinterTown()
        town.begin(.autumn)
        _ = try #require(town.session.shownNote)
        // Out on the other island.
        town.session.world.camera = Camera(centerX: 5, centerY: 7, zoom: 1)
        town.session.acceptNote(animated: false)
        let place = try #require(town.session.world.islandPlaces.first { $0.residents > 0 })
        #expect(town.town.centre == place.focus)
        #expect(town.session.buildRail.openDrawer == .gather)
    }

    @Test("scenario: with a second island the card names its town")
    func namesTheTownWhenThereAreTwo() throws {
        let town = WinterTown()
        town.town.add(.warehouse, at: TileCoordinate(x: 3, y: 3))
        town.begin(.autumn)
        let place = try #require(town.session.world.islandPlaces.first { $0.residents > 0 })
        let name = town.session.islandName(place.islandID)
        #expect(!name.isEmpty)
        #expect(town.session.shownNote?.title == "Winter is coming to \(name)")
    }

    @Test("one farm and no farm have words of their own")
    func fewFarms() throws {
        let one = WinterTown(farms: 1)
        one.begin(.autumn)
        #expect(try #require(one.session.shownNote).text.contains("Your farm will feed about 2 people, and you have 18."))
        let none = WinterTown(farms: 0)
        none.begin(.autumn)
        #expect(try #require(none.session.shownNote).text.contains("none of yours feeds the town yet. You have 18 people."))
    }

    @Test("scenario: enough food stays quiet")
    func enoughFood() {
        let town = WinterTown(farms: 3, houseCount: 1)
        town.begin(.autumn)
        #expect(town.session.shownNote == nil)
    }

    @Test("scenario: a town that knows its winters")
    func knowsItsWinters() {
        let town = WinterTown()
        town.remember(autumn: 18, winter: 18)
        town.begin(.autumn)
        #expect(town.session.shownNote == nil)
    }

    @Test("scenario: the town has outgrown its last winter")
    func outgrown() {
        let town = WinterTown()
        town.remember(autumn: 14, winter: 14)
        town.begin(.autumn)
        #expect(town.session.shownNote?.title == "Winter is coming")
    }

    @Test("a town smaller than in the winter it got through hears nothing")
    func shrunk() {
        let town = WinterTown()
        town.remember(autumn: 24, winter: 24)
        town.begin(.autumn)
        #expect(town.session.shownNote == nil)
    }

    @Test("scenario: an old save's town")
    func oldSavesTown() {
        let town = WinterTown()
        town.remember(autumn: 18, winter: 18)
        town.begin(.summer)
        town.begin(.autumn)
        #expect(town.session.shownNote == nil)
    }

    @Test("scenario: people left last winter")
    func peopleLeft() {
        let town = WinterTown()
        town.remember(autumn: 30, winter: 13)
        town.begin(.autumn)
        #expect(town.session.shownNote?.title == "Winter is coming")
    }

    @Test("a town without residents hears nothing")
    func nobodyThere() {
        let town = WinterTown(houseCount: 0)
        town.begin(.autumn)
        #expect(town.session.shownNote == nil)
    }

    @Test("a world without seasons hears nothing")
    func noSeasons() {
        let town = WinterTown()
        town.session.world.calendar.isActive = false
        town.begin(.autumn)
        #expect(town.session.shownNote == nil)
    }

    @Test("the card is gone once winter has come")
    func tooLate() {
        let town = WinterTown()
        town.session.isUnderSheet = true
        town.begin(.autumn)
        town.begin(.winter)
        town.session.isUnderSheet = false
        town.town.step(1)
        #expect(town.session.shownNote == nil)
    }

    @Test("scenario: the button leads to the farm")
    func button() {
        let town = WinterTown()
        town.begin(.autumn)
        town.session.acceptNote(animated: false)
        #expect(town.session.shownNote == nil)
        #expect(town.session.buildRail.leadingTile == .building(.farm))
    }
}

@MainActor
struct WinterReasonTests {
    private static let winter = "Short of food: farms give half in winter"

    @Test("scenario: winter is the larger part")
    func largerPart() {
        let town = WinterTown()
        town.begin(.winter)
        #expect(town.hungryCardText() == Self.winter)
        // Also once they are leaving.
        #expect(town.hungryCardText(intervals: 3) == Self.winter)
    }

    @Test("scenario: far too few farms in any season")
    func tooFewFarms() {
        let town = WinterTown(farms: 1)
        town.begin(.winter)
        #expect(town.hungryCardText() == "Short of food: residents will leave")
    }

    @Test("scenario: an exact match names winter")
    func exactMatch() {
        let town = WinterTown(farms: 4, houseCount: 5)
        town.begin(.winter)
        #expect(town.hungryCardText() == Self.winter)
    }

    @Test("scenario: people leaving keep the text")
    func peopleLeave() {
        let town = WinterTown()
        town.begin(.winter)
        for house in town.houses {
            town.session.world.populations[house]?.population = 3
        }
        #expect(town.hungryCardText() == Self.winter)
    }

    @Test("scenario: spring takes the reason away")
    func spring() {
        let town = WinterTown()
        town.begin(.spring)
        #expect(town.hungryCardText() == "Short of food: residents will leave")
    }

    @Test("the open card of a hungry house says it")
    func onTheCard() {
        let town = WinterTown()
        // Everything the house needs but food.
        var household = HousePopulation()
        household.tier = .citizens
        household.population = 6
        for good in HouseTier.citizens.needs(in: town.session.world.culture) where good != .food {
            household.addStock(good, amount: 999)
        }
        town.session.world.populations[town.houses[0]] = household
        town.begin(.winter)
        for _ in 0 ..< 500 where town.session.snapshot.buildingIssues[town.houses[0]] == nil {
            town.session.step()
        }
        town.session.selectedTile = TileCoordinate(x: 16, y: 5)
        #expect(town.session.inspector.problem == Self.winter)
    }
}
