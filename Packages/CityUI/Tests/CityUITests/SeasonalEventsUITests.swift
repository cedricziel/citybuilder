import Foundation
import SwiftUI
import Testing
#if canImport(AppKit)
import AppKit
#endif
@testable import CityCore
@testable import CityUI

// Scenarios from openspec/changes/add-event-counterplay (platform-shells /
// New Game offers seasonal events; Seasonal events show banners and a chip;
// Ruins inspector).

@MainActor
@Test("scenario: the events toggle reaches the world, default On")
func eventsToggleReachesTheWorld() throws {
    let dialog = NewGameDialogViewModel()
    #expect(dialog.seasonalEvents)
    #expect(try #require(dialog.commit()).seasonalEvents.enabled)
    dialog.seasonalEvents = false
    #expect(try #require(dialog.commit()).seasonalEvents.enabled == false)
    dialog.mode = .scenario
    dialog.seasonalEvents = true
    #expect(try #require(dialog.commit()).seasonalEvents.enabled)
    dialog.seasonalEvents = false
    dialog.cancel()
    #expect(dialog.seasonalEvents)
}

@Test("the events toggle's hint names every seasonal event")
func eventsToggleHintNamesEveryEvent() {
    let hint = NewGameDialogViewModel.seasonalEventsHint.lowercased()
    #expect(SeasonalEvent.allCases.allSatisfy { hint.contains($0.rawValue) })
}

/// A new Normal game with seasonal events on, changed by `change`.
@MainActor
private func eventsSession(change: (inout World) -> Void = { _ in }) -> GameSession {
    var world = World.newGame(layout: .singleIsland, seed: 0, rivals: false, seasonalEvents: true)
    change(&world)
    return GameSession(world: world)
}

@MainActor
@Test("scenario: Fire warning text")
func fireWarningText() throws {
    let session = eventsSession()
    session.noteBannerEvents(in: [.seasonalEventWarned(event: .fire, onset: .summer)])
    let banner = try #require(session.banner)
    #expect(banner.title == "Dry summer ahead")
    let text = "Fire risk is high next season. A fire watch puts out fires within 8 tiles that its roads reach, "
        + "and a road between buildings stops the flames."
    #expect(banner.description == text)
}

@MainActor
@Test("scenario: an ignition names the building")
func ignitionBannerNamesTheBuilding() throws {
    let session = eventsSession()
    session.noteBannerEvents(in: [.buildingCaughtFire(building: EntityID(raw: 3), kind: .sawmill)])
    let banner = try #require(session.banner)
    #expect(banner.title == "Fire!")
    #expect(banner.description.hasPrefix("A sawmill is burning."))
}

@MainActor
@Test("scenario: the fire end banners")
func fireEndBanners() {
    let session = eventsSession()
    session.noteBannerEvents(in: [.seasonalEventEnded(event: .fire, toll: SeasonalEventToll(count: 2, fires: 3))])
    #expect(session.banner?.description == "2 buildings burnt down. Select the ruins and choose Clear ruins.")
    showNextBanner(session)
    session.noteBannerEvents(in: [.seasonalEventEnded(event: .fire, toll: SeasonalEventToll(count: 0, fires: 1))])
    #expect(session.banner?.description == "Nothing was lost.")
    showNextBanner(session)
    session.noteBannerEvents(in: [.seasonalEventEnded(event: .fire, toll: SeasonalEventToll(count: 0, fires: 0))])
    #expect(session.banner?.title == "The dry spell is over")
}

@MainActor
@Test("scenario: Fever end text")
func feverEndText() throws {
    let session = eventsSession()
    session.noteBannerEvents(in: [.seasonalEventEnded(event: .fever, toll: SeasonalEventToll(count: 7))])
    let banner = try #require(session.banner)
    #expect(banner.title == "The fever has passed")
    #expect(banner.description == "7 residents left the town.")
}

@MainActor
@Test("scenario: a blight's onset names its end")
func blightOnsetNamesItsEnd() {
    let session = eventsSession { world in
        world.tickCount = 600
        world.seasonalEvents.active = ActiveSeasonalEvent(event: .blight, startTick: 600, lastTick: 1199)
    }
    session.noteBannerEvents(in: [.seasonalEventStarted(event: .blight)])
    #expect(session.banner?.description == "Fields in the marked area yield nothing until End of Summer 1200. The market sells more food.")
}

@MainActor
@Test("scenario: Blight end text")
func blightEndText() {
    let session = eventsSession()
    session.noteBannerEvents(in: [.seasonalEventEnded(event: .blight, toll: SeasonalEventToll(count: 5))])
    #expect(session.banner?.title == "The blight has passed")
    #expect(session.banner?.description == "The fields yield in full again. 5 residents left the town hungry.")
    let none = eventsSession()
    none.noteBannerEvents(in: [.seasonalEventEnded(event: .blight, toll: SeasonalEventToll(count: 0))])
    #expect(none.banner?.title == "The blight has passed")
    #expect(none.banner?.description == "The fields yield in full again. No one left hungry.")
}

@MainActor
@Test("scenario: clearing ruins without the money")
func clearingRuinsWithoutMoneyBanner() throws {
    let session = eventsSession { world in
        let id = EntityID(raw: world.nextEntityRaw)
        world.nextEntityRaw += 1
        world.buildings[id] = Building(id: id, kind: .ruins, anchor: TileCoordinate(x: 2, y: 2), state: .operational, ruinOf: .house)
    }
    let ruins = try #require(session.world.buildings.values.first { $0.kind == .ruins })
    session.noteBannerEvents(in: [.demolitionRejected(building: ruins.id, reason: .notEnoughMoney)])
    #expect(session.banner?.title == "Not enough money")
    #expect(session.banner?.description == "Clearing these ruins costs $15.")
}

@MainActor
@Test("scenario: Warning banner and chip")
func warningChipText() {
    let fire = EventChip(SeasonalEventOnset(event: .fire, season: .summer))
    #expect(fire.text == "Fire risk · Summer")
    #expect(EventChip(SeasonalEventOnset(event: .blight, season: .summer)).text == "Blight · Summer")
    #expect(EventChip(SeasonalEventOnset(event: .fever, season: .autumn)).text == "Fever · Autumn")
    #expect(EventChip(SeasonalEventOnset(event: .festival, season: .autumn)).text == "Festival · by Autumn")
    let hud = HUDViewModel()
    var world = World.newGame()
    world.seasonalEvents.warned = SeasonalEventOnset(event: .fire, season: .summer)
    hud.apply(world.snapshot())
    #expect(hud.eventChip == fire)
}

@MainActor
@Test("scenario: tapping the chip shows the warning again")
func chipReplaysTheWarning() {
    let session = eventsSession { world in
        world.seasonalEvents.warned = SeasonalEventOnset(event: .fire, season: .autumn)
    }
    #expect(session.banner == nil)
    session.replaySeasonalWarning()
    #expect(session.banner?.title == "Dry autumn ahead")
}

@MainActor
@Test("scenario: Inspecting burnt house ruins")
func inspectingBurntHouseRuins() {
    var world = World.newGame(layout: .singleIsland, seed: 0, rivals: false)
    let id = EntityID(raw: world.nextEntityRaw)
    world.nextEntityRaw += 1
    let anchor = TileCoordinate(x: 2, y: 2)
    // Burnt down in summer 1202, two years and a season after the start.
    let burnt = 2 * CalendarState.ticksPerYear + CalendarState.ticksPerSeason + 120
    world.buildings[id] = Building(id: id, kind: .ruins, anchor: anchor, state: .operational, ruinOf: .house, burntAtTick: burnt)
    world.occupiedTiles[anchor] = id
    world.tickCount = 3 * CalendarState.ticksPerYear
    world.economy.balance = 100
    let model = InspectorViewModel.make(from: world.snapshot(), tile: anchor, buildings: world.buildings)
    #expect(model.title == "Ruins of a house")
    #expect(model.frontLines.contains("Burnt down in Summer 1202"))
    #expect(model.demolish == DemolishButton(title: "Clear ruins — $15", isEnabled: true))
    world.economy.balance = 10
    let poor = InspectorViewModel.make(from: world.snapshot(), tile: anchor, buildings: world.buildings)
    #expect(poor.demolish?.isEnabled == false)
}

@MainActor
@Test("scenario: a burning building's demolish names its cost")
func burningBuildingDemolishNamesItsCost() {
    var world = World.newGame(layout: .singleIsland, seed: 0, rivals: false)
    let id = EntityID(raw: world.nextEntityRaw)
    world.nextEntityRaw += 1
    let anchor = TileCoordinate(x: 2, y: 2)
    world.buildings[id] = Building(id: id, kind: .sawmill, anchor: anchor, state: .burning)
    world.occupiedTiles[anchor] = id
    let model = InspectorViewModel.make(from: world.snapshot(), tile: anchor, buildings: world.buildings)
    #expect(model.demolish?.title == "Pull down — $30")
    #expect(model.frontLines.contains("Burning"))
}

@MainActor
@Test("scenario: one building burnt down")
func oneBuildingBurntDown() {
    let session = eventsSession()
    session.noteBannerEvents(in: [.seasonalEventEnded(event: .fire, toll: SeasonalEventToll(count: 1, fires: 1))])
    #expect(session.banner?.description == "1 building burnt down. Select the ruins and choose Clear ruins.")
}

@MainActor
@Test("scenario: the chip says a fire is burning")
func chipReplayWhileBurning() {
    let session = eventsSession { world in
        let id = EntityID(raw: world.nextEntityRaw)
        world.nextEntityRaw += 1
        world.buildings[id] = Building(id: id, kind: .sawmill, anchor: TileCoordinate(x: 2, y: 2), state: .burning)
        world.seasonalEvents.active = ActiveSeasonalEvent(event: .fire, startTick: 0, lastTick: 1199)
        var fire = FireEventState(ignitionTicks: [])
        fire.fires = [Fire(building: id, ignitionTick: 0)]
        world.seasonalEvents.fire = fire
    }
    session.replaySeasonalWarning()
    #expect(session.banner?.title == "Fire!")
    #expect(session.banner?.description.hasPrefix("A sawmill is burning.") == true)
}

@MainActor
@Test("scenario: the tile menu prices clearing ruins")
func tileMenuPricesRuins() {
    var world = World.newGame(layout: .singleIsland, seed: 0, rivals: false)
    let id = EntityID(raw: world.nextEntityRaw)
    world.nextEntityRaw += 1
    let anchor = TileCoordinate(x: 2, y: 2)
    world.buildings[id] = Building(id: id, kind: .ruins, anchor: anchor, state: .operational, ruinOf: .house)
    world.occupiedTiles[anchor] = id
    let session = GameSession(world: world)
    let items = session.tileMenuViewModel(for: anchor).items
    #expect(items.contains(.demolishPaid("Clear ruins — $15")))
    #expect(TileMenuItem.demolishPaid("Clear ruins — $15").title == "Clear ruins — $15")
}

// A 300-point phone with the first steps leaves the chip 78 points; without them, 300.
#if canImport(AppKit)
@MainActor
@Test("scenario: the chip never truncates on a 300-point phone with the first steps")
func chipOnANarrowPhoneWithFirstSteps() {
    let phone = HUDLayout.make(size: CGSize(width: 320, height: 568), idiom: .phone)
    let chip = EventChip(SeasonalEventOnset(event: .fire, season: .summer), burning: 0)
    let label = NSHostingController(rootView: EventChipLabel(chip: chip, layout: phone))
    #expect(label.sizeThatFits(in: CGSize(width: 78, height: 100)).width == EventChipLayout.minimumTapSide)
    #expect(label.sizeThatFits(in: CGSize(width: 300, height: 100)).width > 78)
}

@MainActor
@Test("scenario: the glyph-only chip's tap target takes no room in the column")
func glyphOnlyChipKeepsTheRowShort() {
    let phone = HUDLayout.make(size: CGSize(width: 320, height: 568), idiom: .phone)
    let chip = EventChip(SeasonalEventOnset(event: .fire, season: .summer), burning: 0)
    let label = NSHostingController(rootView: EventChipLabel(chip: chip, layout: phone))
    #expect(label.sizeThatFits(in: CGSize(width: 78, height: 100)).height == EventChipLayout.chipHeight)
    #expect(EventChipLayout.chipHeight + 2 * EventChipLayout.tapOutset(layout: phone) == EventChipLayout.minimumTapSide)
}
#endif

@Test("scenario: on Apple TV the chip is tall enough to focus")
func chipOnAppleTV() {
    let tv = HUDLayout.make(size: CGSize(width: 1920, height: 1080), idiom: .tv)
    let phone = HUDLayout.make(size: CGSize(width: 402, height: 874), idiom: .phone)
    #expect(EventChipLayout.height(layout: tv) == tv.controlHeight)
    #expect(EventChipLayout.height(layout: phone) == EventChipLayout.chipHeight)
}

// MARK: - Festival

/// End of spring 1204: a festival requested that spring is due then.
private let spring1204End = 4 * CalendarState.ticksPerYear + CalendarState.ticksPerSeason - 1

/// A session whose town asks for 12 bread and 8 wine by the end of spring 1204.
@MainActor
private func festivalSession() -> GameSession {
    eventsSession { world in
        world.orders.orders = [
            order(1, issuer: .town, good: .bread, quantity: 12, reward: 0, deadline: spring1204End, template: .townBread),
            order(2, issuer: .town, good: .wine, quantity: 8, reward: 0, deadline: spring1204End, template: .townWine)
        ]
        world.seasonalEvents.festival = FestivalRequest(orders: [1, 2])
        world.seasonalEvents.active = ActiveSeasonalEvent(event: .festival, startTick: 0, lastTick: spring1204End + 1)
    }
}

@MainActor
@Test("scenario: Festival request names its deadline")
func festivalRequestNamesItsDeadline() throws {
    let session = festivalSession()
    session.noteBannerEvents(in: [.seasonalEventWarned(event: .festival, onset: .spring)])
    let banner = try #require(session.banner)
    #expect(banner.title == "The town wants a festival")
    let text = "Deliver 12 bread and 8 wine by End of Spring 1204. Accept both on the order board. "
        + "Houses near the market then advance faster and pay more tax for a year."
    #expect(banner.description == text)
}

@MainActor
@Test("scenario: the festival banners for held and called off")
func festivalHeldAndMissedBanners() throws {
    let session = eventsSession { world in
        world.seasonalEvents.festivalUntil = spring1204End
    }
    session.noteBannerEvents(in: [.seasonalEventStarted(event: .festival)])
    let held = try #require(session.banner)
    #expect(held.title == "Festival!")
    #expect(held.description == "Houses near the market advance faster and pay 10% more tax until End of Spring 1204.")
    showNextBanner(session)
    session.noteBannerEvents(in: [.seasonalEventEnded(event: .festival, toll: SeasonalEventToll(count: 0))])
    #expect(session.banner?.title == "The festival was called off")
}

@MainActor
@Test("scenario: festival orders show no order banners")
func festivalOrdersShowNoOrderBanners() {
    let session = festivalSession()
    session.noteBannerEvents(in: [.orderOffered(order: 1, issuer: .town)])
    #expect(session.banner == nil)
}

@MainActor
@Test("scenario: the festival chip shows the request again")
func festivalChipReplaysTheRequest() {
    let session = festivalSession()
    session.replaySeasonalWarning()
    #expect(session.banner?.title == "The town wants a festival")
}

@MainActor
@Test("scenario: tapping the chip in a blight centres the camera on the marked area")
func chipCentresTheMarkedArea() {
    let session = eventsSession { world in
        world.seasonalEvents.warned = SeasonalEventOnset(event: .blight, season: .summer)
        world.seasonalEvents.marked = MarkedArea(around: TileBoundingBox(minX: 20, minY: 30, maxX: 21, maxY: 31), radius: 6)
    }
    session.replaySeasonalWarning(animated: false)
    let camera = session.world.camera
    #expect(camera.centerX == 21)
    #expect(camera.centerY == 31)
    #expect(session.banner?.title == "Damp weather: blight is coming")
}

@MainActor
@Test("scenario: the chip centres on the marked area as the map clips it")
func chipCentresTheClippedArea() {
    let session = eventsSession { world in
        world.seasonalEvents.warned = SeasonalEventOnset(event: .blight, season: .summer)
        world.seasonalEvents.marked = MarkedArea(around: TileBoundingBox(minX: 0, minY: 0, maxX: 1, maxY: 1), radius: 6)
    }
    session.replaySeasonalWarning(animated: false)
    let camera = session.world.camera
    // Tiles 0...7 on each axis: the area left of and above the map is not there.
    #expect(camera.centerX == 4)
    #expect(camera.centerY == 4)
}

/// A new world in summer 1202 with a player `kind` at (2, 2), inside the
/// area of a `event` under way since the season began.
@MainActor
private func inspectedInEvent(_ kind: BuildingKind, _ event: SeasonalEvent, marked: Bool = true) -> InspectorViewModel {
    var world = World.newGame(layout: .singleIsland, seed: 0, rivals: false)
    let id = EntityID(raw: world.nextEntityRaw)
    world.nextEntityRaw += 1
    let anchor = TileCoordinate(x: 2, y: 2)
    let building = Building(id: id, kind: kind, anchor: anchor, state: .operational)
    world.buildings[id] = building
    world.occupiedTiles[anchor] = id
    var population = HousePopulation()
    population.population = 4
    if kind == .house { world.populations[id] = population }
    let start = 2 * CalendarState.ticksPerYear + CalendarState.ticksPerSeason
    world.tickCount = start + 100
    world.seasonalEvents.active = ActiveSeasonalEvent(event: event, startTick: start, lastTick: start + CalendarState.ticksPerSeason - 1)
    let around = marked ? building.bounds : Building(id: id, kind: kind, anchor: TileCoordinate(x: 40, y: 40)).bounds
    world.seasonalEvents.marked = MarkedArea(around: around, radius: 6)
    return InspectorViewModel.make(from: world.snapshot(), tile: anchor, buildings: world.buildings)
}

@MainActor
@Test("scenario: a blighted field's inspector names the blight and its end")
func blightedFieldInspector() {
    let model = inspectedInEvent(.farm, .blight)
    #expect(model.frontLines.contains("Blighted: yields nothing until End of Summer 1202"))
    #expect(!inspectedInEvent(.farm, .blight, marked: false).frontLines.contains { $0.hasPrefix("Blighted") })
}

@MainActor
@Test("scenario: a house a fever holds back says so and names the answer")
func feverHouseInspector() {
    let model = inspectedInEvent(.house, .fever)
    #expect(model.frontLines.contains("Fever: can't advance, residents leave. A physician with herbs within 8 tiles keeps it safe"))
    #expect(!inspectedInEvent(.house, .fever, marked: false).frontLines.contains { $0.hasPrefix("Fever") })
    #expect(!inspectedInEvent(.house, .blight).frontLines.contains { $0.hasPrefix("Fever") || $0.hasPrefix("Blighted") })
}

@Test("the event lines read in German")
func eventLinesInGerman() {
    #expect(GameText.string("inspector.blighted", "Ende Sommer 1202", in: .de) == "Fäule: trägt nichts bis Ende Sommer 1202")
    #expect(GameText.string("inspector.fever", 8, in: .de).hasSuffix("im Umkreis von 8 Feldern schützt das Haus"))
}
