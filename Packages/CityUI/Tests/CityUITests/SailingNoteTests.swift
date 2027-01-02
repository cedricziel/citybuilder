import Foundation
import Testing
@testable import CityCore
@testable import CityUI

// Spec: `platform-shells` / A house asks for the luxury, The first luxury
// after sailing, A ship that waits too long. CityCore's tests say when each
// comes; these say what the player sees.

@MainActor
struct SailingNoteTests {
    @Test("the question names the crop's island and offers two buttons")
    func question() throws {
        let town = PortTown.islandGame()
        let camera = town.session.world.camera
        town.askForLuxury()
        let note = try #require(town.session.shownNote)
        #expect(note.title == "Your first citizens want beer")
        #expect(note.text == "With beer they pay more tax, and later they can move up. "
            + "Hops don't grow here, but they do on \(town.colonyName), another island of yours.")
        #expect(note.action == "Show me \(town.colonyName)")
        #expect(note.dismiss == "Not now")
        #expect(!town.session.isPaused)
        #expect(town.session.selectedTile == nil)
        #expect(town.session.world.camera == camera)
    }

    @Test("Not now closes the question, and no card appears")
    func notNow() throws {
        let town = PortTown.islandGame()
        town.askForLuxury()
        town.session.dismissNote()
        #expect(town.session.shownNote == nil)
        town.step()
        #expect(town.session.shownNote == nil)
        #expect(town.session.sailingCard == nil)

        let loaded = try GameSession(world: JSONDecoder().decode(World.self, from: JSONEncoder().encode(town.session.world)))
        for _ in 0 ..< 5 {
            loaded.step()
        }
        #expect(loaded.shownNote == nil)
    }

    @Test("the question closes after 20 seconds of play")
    func timesOut() {
        let town = PortTown.islandGame()
        town.askForLuxury()
        town.session.isPaused = true
        town.fire(BannerCountdown.lifetime * 2)
        #expect(town.session.shownNote != nil)
        town.session.isPaused = false
        town.fire(BannerCountdown.lifetime - 1)
        #expect(town.session.shownNote != nil)
        town.fire(1)
        #expect(town.session.shownNote == nil)
    }

    @Test("the question waits for an open panel and then has its full time")
    func waitsForAPanel() {
        let town = PortTown.islandGame()
        town.askForLuxury()
        town.fire(BannerCountdown.lifetime - 1)
        town.session.handleTap(at: PortTown.colonyPortSpot)
        #expect(town.session.shownNote == nil)
        town.fire(BannerCountdown.lifetime * 2)
        town.session.selectedTile = nil
        town.fire(BannerCountdown.lifetime - 1)
        #expect(town.session.shownNote != nil)
    }

    @Test("the question waits under a sheet")
    func waitsUnderASheet() {
        let town = PortTown.islandGame()
        town.askForLuxury()
        town.session.isUnderSheet = true
        town.fire(BannerCountdown.lifetime * 2)
        #expect(town.session.shownNote == nil)
        town.session.isUnderSheet = false
        town.fire(1)
        #expect(town.session.shownNote != nil)
    }

    @Test("the question waits while a new route is announced")
    func waitsForTheRouteBanner() {
        let town = PortTown.islandGame()
        town.store(12, .wood)
        town.bring(.wood)
        #expect(town.session.routeBanner != nil)
        town.askForLuxury()
        #expect(town.session.shownNote == nil)
        town.fire(BannerCountdown.lifetime)
        #expect(town.session.routeBanner == nil)
        #expect(town.session.shownNote != nil)
    }

    @Test("scenario: show me leads to the port")
    func showMe() throws {
        let town = PortTown.islandGame(colonyPort: false)
        town.askForLuxury()
        let site = try #require(town.session.world.harbour(on: town.colonyIsland))
        town.session.acceptNote(animated: false)
        #expect(town.centre == site)
        #expect(town.session.world.canPlace(.port, at: town.centre) == .allowed)
        #expect(town.session.shownNote == nil)
        #expect(town.session.sailingCard != nil)
        #expect(town.session.buildRail.openDrawer == BuildCategory.of(.port))
        #expect(town.session.buildRail.leadingTile == .building(.port))
    }

    @Test("scenario: the steps wait for Show me")
    func waitsForShowMe() {
        let town = PortTown.islandGame()
        town.askForLuxury()
        town.session.dismissNote()
        town.step()
        #expect(town.session.sailingCard == nil)
    }

    @Test("scenario: the ship gets the credit")
    func thanks() throws {
        let town = PortTown.islandGame()
        town.addHomeStore(without: [])
        let colony = town.colonyIsland
        town.session.world.islandGame?.luxuryFrom = colony
        let house = town.addCitizens()
        // Moving up a tier takes its time.
        town.step(200)
        let note = try #require(town.session.shownNote)
        #expect(note.title == "Beer, thanks to your ship")
        #expect(note.text == "The first beer from \(town.colonyName)'s hops is here. This family now pays more tax.")
        #expect(note.action == "Go to the house")
        #expect(note.dismiss == nil)

        let anchor = try #require(town.session.world.buildings[house]?.anchor)
        town.session.acceptNote(animated: false)
        #expect(abs(town.session.world.camera.centerX - Double(anchor.x)) <= 1)
        #expect(abs(town.session.world.camera.centerY - Double(anchor.y)) <= 1)
        #expect(town.session.shownNote == nil)

        let second = town.addCitizens(at: TileCoordinate(x: 20, y: 5))
        town.step(200)
        #expect(town.session.world.populations[second]?.tier == .merchants)
        #expect(town.session.shownNote == nil)
    }

    private func idleTown(storing goods: [Good: Int]) -> PortTown {
        let town = PortTown.islandGame()
        for (good, amount) in goods {
            town.store(amount, good)
        }
        town.session.world.tickCount = 3 * CalendarState.ticksPerYear - 1
        town.step(1)
        return town
    }

    @Test("scenario: an idle ship speaks up once")
    func idleShip() throws {
        let town = idleTown(storing: [.wood: 40, .planks: 20])
        let note = try #require(town.session.shownNote)
        #expect(note.title == "Your ship is still at anchor")
        #expect(note.text == "Goods wait on \(town.colonyName): 40 wood, 20 planks.")
        #expect(note.action == "Ships & islands")
        #expect(note.dismiss == nil)
        town.session.acceptNote(animated: false)
        #expect(town.session.isRoutesPresented)
        #expect(town.session.shownNote == nil)
    }

    @Test("the idle ship names three goods at most, the largest amounts first")
    func threeGoods() {
        let town = idleTown(storing: [.wood: 40, .planks: 20, .cloth: 30, .tools: 5])
        #expect(town.session.shownNote?.text == "Goods wait on \(town.colonyName): 40 wood, 30 cloth, 20 planks.")
    }

    @Test("the idle ship with nothing to fetch says what it can do")
    func nothingInStore() {
        let town = idleTown(storing: [:])
        #expect(town.session.shownNote?.text == "It can bring goods home from \(town.colonyName).")
    }

    @Test("scenario: the house still asks")
    func asksAfterTheIdleShip() {
        let town = idleTown(storing: [:])
        town.askForLuxury()
        town.session.dismissNote()
        town.fire(1)
        #expect(town.session.shownNote?.title == "Your first citizens want beer")
    }

    @Test("a route set in Ships & islands takes the idle ship's note with it")
    func routeSetUnderTheSheet() {
        let town = idleTown(storing: [.wood: 40])
        town.session.isUnderSheet = true
        town.fire(1)
        town.session.enqueue(.bringHome(port: town.colonyPort, good: .wood))
        town.fire(1)
        town.session.isUnderSheet = false
        town.fire(1)
        #expect(town.session.shownNote == nil)
    }

    @Test("the question is dropped once the wish is gone or a ship brings the crop", arguments: [true, false])
    func questionNoLongerHolds(fetched: Bool) {
        let town = PortTown.islandGame()
        town.session.isUnderSheet = true
        town.askForLuxury()
        if fetched {
            let colony = town.colonyIsland
            town.session.world.islandGame?.luxuryFrom = colony
        } else {
            town.store(12, .hops)
            town.session.enqueue(.bringHome(port: town.colonyPort, good: .hops))
        }
        town.step()
        #expect(town.session.world.shipsLuxuryHome == !fetched)
        town.session.isUnderSheet = false
        town.fire(1)
        #expect(town.session.shownNote == nil)
    }

    @Test("the idle ship names what waits when its note shows")
    func idleTextIsCurrent() {
        let town = PortTown.islandGame()
        town.session.isUnderSheet = true
        town.store(40, .wood)
        town.session.world.tickCount = 3 * CalendarState.ticksPerYear - 1
        town.step(1)
        town.store(20, .planks)
        town.session.isUnderSheet = false
        town.fire(1)
        #expect(town.session.shownNote?.text == "Goods wait on \(town.colonyName): 40 wood, 20 planks.")
    }

    @Test("scenario: the house card promises no beer that merchants get")
    func houseCardBesideMerchants() {
        let town = PortTown.islandGame()
        let spot = TileCoordinate(x: 20, y: 8)
        let house = town.addCitizens(at: spot), neighbor = town.addCitizens(at: TileCoordinate(x: 22, y: 8))
        town.askForLuxury()
        func lines() -> [String] {
            InspectorViewModel.make(from: town.session.world.snapshot(), tile: spot, buildings: town.session.world.buildings).frontLines
        }
        #expect(lines().contains("Beer would bring $2 more tax"))
        town.session.world.populations[neighbor]?.tier = .merchants
        #expect(!lines().contains { $0.contains("more tax") })
        town.session.world.populations[house]?.addStock(.beer, amount: 1)
        #expect(lines().contains("Has beer: $2 more tax"))
    }

    @Test("scenario: the house card says what a beer brings")
    func houseCard() throws {
        let town = PortTown.islandGame()
        let house = town.addCitizens(at: TileCoordinate(x: 20, y: 8))
        func lines() throws -> [String] {
            let anchor = try #require(town.session.world.buildings[house]?.anchor)
            return InspectorViewModel.make(
                from: town.session.world.snapshot(), tile: anchor, buildings: town.session.world.buildings
            ).frontLines
        }
        #expect(try !lines().contains { $0.contains("more tax") })
        town.askForLuxury()
        #expect(try lines().contains("Beer would bring $2 more tax"))
        town.session.world.populations[house]?.addStock(.beer, amount: 1)
        #expect(try lines().contains("Has beer: $2 more tax"))
        Language.$scoped.withValue(.de) {
            #expect((try? lines())?.contains("Hat Bier: $2 mehr Steuern") == true)
        }
        town.session.world.islandGame = nil
        #expect(try !lines().contains { $0.contains("more tax") })
    }
}
