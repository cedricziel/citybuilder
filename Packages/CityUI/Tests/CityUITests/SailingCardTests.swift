import Foundation
import Testing
@testable import CityCore
@testable import CityUI

// Spec: `platform-shells` / Sailing steps. CityCore's tests say when each step
// is met; these say how the card follows.

@MainActor
struct SailingCardTests {
    private func shown(_ town: PortTown) -> [Bool] {
        town.session.sailingCard?.rows(idiom: .phone).map(\.isMet) ?? []
    }

    /// Meets the four steps with operational buildings and a route.
    private func buildAll(_ town: PortTown) {
        town.inject(.brewery, at: TileCoordinate(x: 21, y: 4))
        town.inject(.hopGarden, at: TileCoordinate(x: 3, y: 3))
        town.inject(.hopGarden, at: TileCoordinate(x: 3, y: 9))
        town.store(12, .hops)
        town.bring(.hops)
    }

    @Test("Show me puts up four open steps in place of First steps")
    func card() throws {
        let town = PortTown.islandGame(homePort: false, colonyPort: false)
        town.session.step()
        #expect(town.session.firstStepsGuide != nil)
        town.session.showSailingSteps()

        let card = try #require(town.session.guideCard)
        #expect(card.title == "Set sail")
        #expect(card.metCount == 0)
        #expect(card.stepCount == 4)
        #expect(card.ledger == nil)
        let rows = card.rows(idiom: .phone)
        #expect(rows.map(\.title) == [
            "Build a port on \(town.colonyName)",
            "Plant 2 hop gardens beside it",
            "Build a port and a brewery in \(town.homeName)",
            "Bring the hops home"
        ])
        #expect(rows.map(\.reason) == [
            "Ships load and unload there.",
            "Join them to the port by road, so the hops reach the ship.",
            "The brewery turns hops into beer.",
            "Tap the port on \(town.colonyName)."
        ])
        #expect(card.rows(idiom: .mac)[3].reason == "Click the port on \(town.colonyName).")
        #expect(card.rows(idiom: .tv)[3].reason == "Select the port on \(town.colonyName).")
        #expect(town.session.firstStepsGuide == nil)
        #expect(town.session.hud.isFirstStepsExpanded)
    }

    @Test("scenario: built at home first")
    func builtAtHome() {
        let town = PortTown.islandGame(colonyPort: false)
        town.inject(.brewery, at: TileCoordinate(x: 21, y: 4))
        town.session.showSailingSteps()
        #expect(shown(town) == [false, false, true, false])
        #expect(town.session.sailingCard?.rows(idiom: .phone)[2].reason == "")
    }

    @Test("scenario: ports count on their island")
    func portsCountOnTheirIsland() {
        let town = PortTown.islandGame(colonyPort: false)
        town.session.showSailingSteps()
        #expect(shown(town) == [false, false, false, false])
    }

    @Test("a met step stays met after its building is gone")
    func staysMet() {
        let town = PortTown.islandGame()
        town.session.showSailingSteps()
        #expect(shown(town) == [true, false, false, false])
        town.session.enqueue(.demolish(at: PortTown.colonyPortSpot))
        town.step()
        #expect(town.session.world.occupiedTiles[PortTown.colonyPortSpot] == nil)
        #expect(shown(town) == [true, false, false, false])
    }

    @Test("a step met while the card is up is ticked off")
    func followsTheWorld() {
        let town = PortTown.islandGame()
        town.session.showSailingSteps()
        town.inject(.brewery, at: TileCoordinate(x: 21, y: 4))
        town.step(1)
        #expect(shown(town) == [true, false, true, false])
    }

    @Test("hiding Set sail takes the card down, and First steps comes back")
    func closes() {
        let town = PortTown.islandGame()
        town.session.showSailingSteps()
        town.session.hideSailingCard()
        #expect(town.session.sailingCard == nil)
        #expect(town.session.firstStepsGuide != nil)
        town.step()
        #expect(town.session.sailingCard == nil)
    }

    @Test("the card leaves when all four steps are met")
    func leaves() {
        let town = PortTown.islandGame()
        town.session.showSailingSteps()
        buildAll(town)
        #expect(town.session.world.sailingSteps?.met.count == 4)
        #expect(town.session.sailingCard == nil)
    }

    @Test("scenario: a loaded game shows what it had done")
    func loaded() throws {
        let town = PortTown.islandGame()
        buildAll(town)
        let colony = town.colonyIsland
        town.session.world.islandGame?.luxuryFrom = colony
        let route = try #require(town.session.world.routes.keys.first)
        town.session.enqueue(.deleteRoute(id: route))
        town.step(1)

        let session = try GameSession(world: JSONDecoder().decode(World.self, from: JSONEncoder().encode(town.session.world)))
        #expect(session.world.sailingSteps?.met.count == 4)
        session.showSailingSteps()
        #expect(session.sailingCard == nil)
    }

    @Test("a tap on an open step goes to the island it names", arguments: SailingSteps.Step.allCases)
    func tapsGoThere(step: SailingSteps.Step) throws {
        let town = PortTown.islandGame()
        town.session.showSailingSteps()
        let island = step == .homePortAndWorkshop ? town.homeIsland : town.colonyIsland
        let site = try #require(town.session.world.harbour(on: island))
        town.session.showSailingStep(step, animated: false)
        #expect(town.centre == site)
    }

    @Test("with the port still missing, its step leads to a free site")
    func freeSite() throws {
        let town = PortTown.islandGame(colonyPort: false)
        town.session.showSailingSteps()
        let site = try #require(town.session.world.freeShoreSite(for: .port, on: town.colonyIsland))
        town.session.showSailingStep(.port, animated: false)
        #expect(town.centre == site)
        #expect(town.session.buildRail.leadingTile == .building(.port))
    }

    @Test("scenario: the next step is one tap away")
    func nextStep() {
        let town = PortTown.islandGame()
        town.session.showSailingSteps()
        town.session.showSailingStep(.homePortAndWorkshop, animated: false)
        #expect(town.session.buildRail.openDrawer == BuildCategory.of(.brewery))
        #expect(town.session.buildRail.leadingTile == .building(.brewery))
        town.session.showSailingStep(.gardens, animated: false)
        #expect(town.session.buildRail.leadingTile == .building(.hopGarden))
    }

    @Test("without a home port, the home step starts with it")
    func homePortFirst() {
        let town = PortTown.islandGame(homePort: false)
        town.session.showSailingSteps()
        town.session.showSailingStep(.homePortAndWorkshop, animated: false)
        #expect(town.session.buildRail.leadingTile == .building(.port))
    }

    @Test("a step whose buildings are on their way only moves the map")
    func underConstruction() {
        let town = PortTown.islandGame()
        let brewery = town.inject(.brewery, at: TileCoordinate(x: 21, y: 4))
        town.session.world.buildings[brewery]?.state = .constructing
        town.session.showSailingSteps()
        town.session.showSailingStep(.homePortAndWorkshop, animated: false)
        #expect(town.session.buildRail.openDrawer == nil)
        #expect(town.centre == town.session.world.harbour(on: town.homeIsland))
    }

    @Test("scenario: the last step opens the port")
    func lastStep() {
        let town = PortTown.islandGame()
        town.session.showSailingSteps()
        town.session.showSailingStep(.bringHome, animated: false)
        #expect(town.session.selectedTile == PortTown.colonyPortSpot)
        #expect(town.session.buildRail.openDrawer == nil)
    }

    @Test("scenario: the tray leaves the place free", arguments: [CGSize(width: 375, height: 667), CGSize(width: 667, height: 375)])
    func trayLeavesThePlaceFree(size: CGSize) {
        let town = PortTown.islandGame(colonyPort: false)
        town.session.showsPhonePanels = true
        town.session.updateCamera { $0.setZoom(Camera.maxZoom) }
        town.session.setSail(to: town.colonyIsland, animated: false)
        #expect(town.session.buildRail.openDrawer != nil)

        let layout = HUDLayout.make(size: size, idiom: .phone)
        let plot = PlacementHUDLayout.plotFrame(
            anchor: town.centre, footprint: BuildingCatalog.spec(for: .port).footprint,
            camera: town.session.world.camera, viewSize: size
        )
        let paper = 2 * BuildTrayLayout.padding
        if layout.placement == .bottomDock {
            // The dock's buttons are 54 points with 4 around them, and the tray stands 8 above.
            let top = size.height - layout.margin - 62 - 8 - BuildTrayLayout.tileHeight - paper
            #expect(plot.maxY < top)
        } else {
            let end = layout.margin + layout.railInset + BuildTrayLayout.tileWidth(screenWidth: size.width) + paper
            #expect(plot.minX > end)
        }
        #expect(CGRect(origin: .zero, size: size).contains(plot))
    }
}
