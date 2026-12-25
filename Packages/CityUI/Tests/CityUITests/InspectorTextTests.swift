import CityCore
import Testing
@testable import CityUI

/// Spec: `localization` / Player-visible text comes from the catalogs.
struct InspectorTextTests {
    @Test("a German line reads in German")
    func germanLine() {
        let line = GameText.string("inspector.fireWatch.covers", "3 Gebäude", 8, in: .de)
        #expect(line == "Schützt 3 Gebäude im Umkreis von 8 Feldern über Straßen")
    }

    @Test("houses and workshops count in German")
    func germanCounts() {
        #expect(GameText.string("count.house", 1, in: .de) == "1 Haus")
        #expect(GameText.string("count.house", 2, in: .de) == "2 Häuser")
        #expect(GameText.string("count.workshop", 2, in: .de) == "2 Werkstätten")
        #expect(GameText.string("count.roadTile", 1) == "1 road tile")
    }
}
