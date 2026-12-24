import Testing
@testable import CityCore
@testable import CityUI

// Words the German playtests still found in English. Spec: `localization`.

private func german<T>(_ body: () -> T) -> T {
    Language.$scoped.withValue(.de, operation: body)
}

@Test("First steps names its three figures in German")
func firstStepsFiguresAreGerman() {
    let titles = { [FirstStepsLedger.taxTitle, FirstStepsLedger.upkeepTitle, FirstStepsLedger.netTitle] }
    #expect(german(titles) == ["Steuern", "Unterhalt", "Netto"])
    #expect(titles() == ["Tax", "Upkeep", "Net"])
}

@Test("the placement arrows say a direction")
func arrowsSayADirection() {
    let directions: [NudgeDirection] = [.ne, .se, .sw, .nw]
    #expect(german { directions.map(\.spokenLabel) } == ["Nach Nordosten", "Nach Südosten", "Nach Südwesten", "Nach Nordwesten"])
    #expect(directions.map(\.spokenLabel) == ["Move north-east", "Move south-east", "Move south-west", "Move north-west"])
}

@Test("a house names what the next tier needs in German")
func nextTierNeedsAreGerman() {
    let line = german { InspectorViewModel.nextTierLine(after: .peasants, in: .northernEuropean) }
    #expect(line.first?.contains("Bretter") == true, "\(line)")
    #expect(line.first?.contains("planks") == false, "\(line)")
}

@Test("a building named in a sentence is German in German")
func spokenBuildingNames() {
    #expect(german { BuildingKind.townCenter.spokenName } == "Rathaus")
    #expect(BuildingKind.townCenter.spokenName == "town center")
    #expect(german { BuildingKind.charcoalBurner.spokenName } == "Köhlerei")
}

@Test("the Statistics legends and figures are German")
func statisticsNamesAreGerman() {
    let model = StatisticsModel(seasons: [], calendar: CalendarState(startYear: 1200, isActive: true))
    german {
        #expect(StatisticsModel.flowNames == ["Hergestellt", "Verbraucht"])
        #expect(model.moneySeries.map(\.name) == ["Steuern", "Handel", "Unterhalt", "Einkäufe"])
        #expect(model.detail(of: .wood).figures.map(\.title) == ["Hergestellt", "Verbraucht", "Verkauft", "Gekauft", "Im Lager"])
    }
}

@Test("a producer's shares are captioned in German")
func producerCaptionIsGerman() {
    let share = StatisticsModel.ProducerShare(kind: .sawmill, name: "Sägewerk", working: 0.5, waiting: 0.25, stuck: 0.25, blocked: 0)
    #expect(german { share.caption } == "Arbeitet 50 %, wartet 25 %, Stau 25 %, blockiert 0 %")
    #expect(share.caption == "Working 50 %, waiting 25 %, stuck 25 %, blocked 0 %")
}
