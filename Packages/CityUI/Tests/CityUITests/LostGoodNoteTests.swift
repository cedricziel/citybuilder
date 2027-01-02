import Testing
@testable import CityCore
@testable import CityUI

// Spec: `platform-shells` / The game names the good a family moved down for.

struct LostGoodWords: Sendable, CustomTestStringConvertible {
    let good: Good
    var culture = Culture.northernEuropean
    let maker: BuildingKind
    let en: [String]
    let de: [String]

    var testDescription: String {
        "\(good)"
    }
}

private let words = [
    LostGoodWords(
        good: .planks, maker: .sawmill,
        en: ["There are no planks left. Build a sawmill, or buy planks at the market.", "Build a sawmill"],
        de: ["Es gibt keine Bretter mehr. Baue ein Sägewerk oder kaufe Bretter am Markt.", "Sägewerk bauen"]
    ),
    LostGoodWords(
        good: .bread, maker: .bakery,
        en: ["There is no bread left. Build a bakery, and check that it gets flour.", "Build a bakery"],
        de: ["Es gibt kein Brot mehr. Baue eine Bäckerei und prüfe, ob sie Mehl bekommt.", "Bäckerei bauen"]
    ),
    LostGoodWords(
        good: .tools, maker: .toolsmith,
        en: ["There are no tools left. Build a toolsmith, and check that it gets iron and planks.", "Build a toolsmith"],
        de: ["Es gibt kein Werkzeug mehr. Baue eine Schmiede und prüfe, ob sie Eisen und Bretter bekommt.", "Schmiede bauen"]
    ),
    LostGoodWords(
        good: .cloth, maker: .weaver,
        en: ["There is no cloth left. Build a weaver, and check that it gets wool.", "Build a weaver"],
        de: ["Es gibt kein Tuch mehr. Baue eine Weberei und prüfe, ob sie Wolle bekommt.", "Weberei bauen"]
    ),
    LostGoodWords(
        good: .beer, maker: .brewery,
        en: ["There is no beer left. Build a brewery, and check that it gets hops.", "Build a brewery"],
        de: ["Es gibt kein Bier mehr. Baue eine Brauerei und prüfe, ob sie Hopfen bekommt.", "Brauerei bauen"]
    ),
    LostGoodWords(
        good: .wine, culture: .mediterranean, maker: .winery,
        en: ["There is no wine left. Build a winery, and check that it gets grapes.", "Build a winery"],
        de: ["Es gibt keinen Wein mehr. Baue eine Kelterei und prüfe, ob sie Trauben bekommt.", "Kelterei bauen"]
    ),
    LostGoodWords(
        good: .tea, culture: .eastAsian, maker: .teaHouse,
        en: ["There is no tea left. Build a tea house, and check that it gets tea leaves.", "Build a tea house"],
        de: ["Es gibt keinen Tee mehr. Baue ein Teehaus und prüfe, ob es Teeblätter bekommt.", "Teehaus bauen"]
    ),
    LostGoodWords(
        good: .coffee, culture: .middleEastern, maker: .roastery,
        en: ["There is no coffee left. Build a roastery, and check that it gets coffee cherries.", "Build a roastery"],
        de: ["Es gibt keinen Kaffee mehr. Baue eine Rösterei und prüfe, ob sie Kaffeekirschen bekommt.", "Rösterei bauen"]
    )
]

/// A town whose one family of merchants has just moved back down.
@MainActor
private struct FallenTown {
    let session: GameSession
    let house: EntityID
    let store: EntityID

    init(_ culture: Culture = .northernEuropean, researched: Bool = true) throws {
        var world = town([.townCenter, .house])
        world.culture = culture
        if !researched { world.research = ResearchState(researched: []) }
        house = try #require(world.buildings.values.first { $0.kind == .house }).id
        store = try #require(world.buildings.values.first { $0.kind == .townCenter }).id
        world.populations[house]?.tier = .citizens
        session = GameSession(world: world)
    }

    func tell(_ good: Good) {
        session.noteSailingEvents(in: [.familyLostGood(house: house, good: good)])
        session.presentSailingNote(in: session.snapshot)
    }
}

@MainActor
@Test("scenario: the banner names the good and the way out", arguments: words)
func scenarioTheBannerNamesTheGood(expected: LostGoodWords) throws {
    for (language, lines) in [(Language.en, expected.en), (.de, expected.de)] {
        try Language.$scoped.withValue(language) {
            let fallen = try FallenTown(expected.culture)
            fallen.tell(expected.good)
            let note = try #require(fallen.session.shownNote)
            #expect(note.title == GameText.string("lostLuxury.title"))
            #expect(note.text == lines[0])
            #expect(note.action == lines[1])
            #expect(note.hasCross)
        }
    }
}

@MainActor
@Test("scenario: the button opens the build tray", arguments: words)
func scenarioTheButtonOpensTheBuildTray(expected: LostGoodWords) throws {
    let fallen = try FallenTown(expected.culture)
    fallen.tell(expected.good)
    fallen.session.acceptNote(animated: false)
    #expect(fallen.session.buildRail.openDrawer == BuildCategory.of(expected.maker))
    #expect(fallen.session.buildRail.leadingTile == expected.maker)
    #expect(fallen.session.shownNote == nil)
}

@MainActor
@Test("scenario: a building not yet open gets no button")
func scenarioABuildingNotYetOpenGetsNoButton() throws {
    let fallen = try FallenTown(researched: false)
    #expect(fallen.session.isLocked(.toolsmith))
    fallen.tell(.tools)
    let note = try #require(fallen.session.shownNote)
    #expect(note.action == nil)
    #expect(note.hasCross)
}

@MainActor
@Test("scenario: a good back in the store silences the banner")
func scenarioAGoodBackInTheStoreSilencesTheBanner() throws {
    var world = try FallenTown().session.world
    let store = try #require(world.buildings.values.first { $0.kind == .townCenter }).id
    let house = try #require(world.buildings.values.first { $0.kind == .house }).id
    var pile = try #require(world.stockpiles[store])
    _ = pile.deposit(.bread, amount: 5)
    world.stockpiles[store] = pile
    let session = GameSession(world: world)
    session.noteSailingEvents(in: [.familyLostGood(house: house, good: .bread)])
    session.presentSailingNote(in: session.snapshot)
    #expect(session.shownNote == nil)
}

@MainActor
@Test("a family that moved up again silences the banner")
func aFamilyThatMovedUpSilencesTheBanner() throws {
    var world = try FallenTown().session.world
    let house = try #require(world.buildings.values.first { $0.kind == .house }).id
    world.populations[house]?.tier = .merchants
    let session = GameSession(world: world)
    session.noteSailingEvents(in: [.familyLostGood(house: house, good: .bread)])
    session.presentSailingNote(in: session.snapshot)
    #expect(session.shownNote == nil)
}
