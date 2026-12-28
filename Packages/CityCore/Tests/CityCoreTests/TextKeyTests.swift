import Testing
@testable import CityCore

// The keys as the string tables and the audio bindings hold them. The sources spell them out, because
// turning a case into text by reflection stalled the main thread for 1.4 seconds (#946).

@Test("a season's name and key")
func seasonNamesAndKeys() {
    #expect(Season.allCases.map(\.name) == ["spring", "summer", "autumn", "winter"])
    #expect(Season.allCases.map(\.nameKey) == ["season.spring", "season.summer", "season.autumn", "season.winter"])
}

@Test("a history event's title and text keys")
func historyEventKeys() {
    #expect(HistoryEvent.allCases.map(\.titleKey) == [
        "history.bountifulHarvest.title", "history.tradeCaravan.title",
        "history.travellingScholar.title", "history.ratsInTheGranary.title"
    ])
    #expect(HistoryEvent.allCases.map(\.message.key) == [
        "history.bountifulHarvest.text", "history.tradeCaravan.text",
        "history.travellingScholar.text", "history.ratsInTheGranary.text"
    ])
}

@Test("a scenario's title and blurb keys")
func scenarioKeys() {
    #expect(Scenario.allCases.map(\.titleKey) == [
        "scenario.firstHarvest.title", "scenario.guildTown.title",
        "scenario.steamAndSmoke.title", "scenario.islandRivalry.title"
    ])
    #expect(Scenario.allCases.map(\.blurbKey) == [
        "scenario.firstHarvest.blurb", "scenario.guildTown.blurb",
        "scenario.steamAndSmoke.blurb", "scenario.islandRivalry.blurb"
    ])
}
