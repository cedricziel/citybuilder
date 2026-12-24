@testable import CityCore
@testable import CityUI

/// Two islands, a port on each and a free ship, behind a session. The home
/// island lies under the map's centre, the colony west of it.
@MainActor
struct PortTown {
    static let colonyPortSpot = TileCoordinate(x: 8, y: 7)
    static let homePortSpot = TileCoordinate(x: 24, y: 7)
    static let secondPortSpot = TileCoordinate(x: 8, y: 11)

    let session: GameSession

    init(homePort: Bool = true, colonyPort: Bool = true, ship: Bool = true) {
        var world = World.twoIslandsFixture()
        if colonyPort { Self.add(.port, at: Self.colonyPortSpot, to: &world) }
        if homePort { Self.add(.port, at: Self.homePortSpot, to: &world) }
        if ship {
            let id = EntityID(raw: 9000)
            world.ships[id] = Ship(
                id: id, position: Fixed2D(TileCoordinate(x: 12, y: 2)), heading: .zero, routeID: nil,
                waypointIdx: 0, cargo: [:], state: .idle, shipClass: .default
            )
        }
        world.camera = Camera(centerX: 5, centerY: 7, zoom: 1)
        session = GameSession(world: world)
    }

    /// The tile the camera is centred on.
    var centre: TileCoordinate {
        TileCoordinate(x: Int(session.world.camera.centerX.rounded()), y: Int(session.world.camera.centerY.rounded()))
    }

    var colonyPort: EntityID {
        id(at: Self.colonyPortSpot)
    }

    var homeName: String {
        name(at: Self.homePortSpot)
    }

    var colonyName: String {
        name(at: Self.colonyPortSpot)
    }

    func id(at tile: TileCoordinate) -> EntityID {
        session.world.occupiedTiles[tile] ?? EntityID(raw: 0)
    }

    private func name(at tile: TileCoordinate) -> String {
        let island = session.world.islandID(at: TileCoordinate(x: tile.x > 12 ? 20 : 3, y: tile.y))
        return GameText.townName(session.world.islands.first { $0.id == island }?.name ?? "")
    }

    @discardableResult
    func add(_ kind: BuildingKind, at anchor: TileCoordinate) -> EntityID {
        Self.add(kind, at: anchor, to: &session.world)
    }

    func store(_ amount: Int, _ good: Good, in building: EntityID? = nil) {
        _ = session.world.stockpiles[building ?? colonyPort]?.deposit(good, amount: amount)
    }

    /// Taps the port and reads what its callout says.
    func open(_ tile: TileCoordinate = colonyPortSpot) -> PortHomeSection? {
        session.selectedTile = nil
        session.handleTap(at: tile)
        return session.portHomeSection
    }

    /// Brings `good` home from the colony port and lets the command apply.
    func bring(_ good: Good) {
        _ = open()
        session.bringHome(good)
        session.step()
    }

    @discardableResult
    private static func add(_ kind: BuildingKind, at anchor: TileCoordinate, to world: inout World) -> EntityID {
        world.pendingCommands.append(.place(kind, at: anchor))
        _ = world.tick()
        guard let id = world.occupiedTiles[anchor] else { preconditionFailure("\(kind) at \(anchor) was refused") }
        world.buildings[id]?.state = .operational
        return id
    }
}
