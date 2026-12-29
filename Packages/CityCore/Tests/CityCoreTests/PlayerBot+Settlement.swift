@testable import CityCore

extension World {
    var settledIslandIDs: Set<IslandID> {
        Set(islandsToSettle.filter(\.isSettled).map(\.islandID))
    }

    /// The player's buildings of `kind` on `island`, oldest first.
    func playerBuildings(_ kind: BuildingKind, on island: IslandID?, map: [TileCoordinate: IslandID]) -> [Building] {
        buildings.values
            .filter { $0.kind == kind && $0.owner == .player && islandFor(building: $0, tileToIsland: map) == island }
            .sorted { $0.id.raw < $1.id.raw }
    }
}

/// The scripted player's settling (`settle-a-new-island` D9): it pays when it
/// can, builds a port and huts beside the forest on the new island, and sets
/// the home route for wood. It never gets goods or money from the test.
struct SettlementKit {
    let home: Building
    /// Lumberjack huts it builds on each island it settles.
    let huts: Int
    /// It settles this many islands and no more.
    let maxIslands: Int

    /// The trees a hut wants in reach to work at full pace (D5).
    private static let fullPaceForest = 14

    mutating func takeTurn(_ world: inout World) {
        let settled = world.islandsToSettle.count(where: \.isSettled)
        if settled < maxIslands, let offer = world.settlementOffer, world.settlementRefusal(of: offer.islandID) == nil {
            world.enqueue(.settleIsland(offer.islandID))
        }
        let map = world.tileToIslandMap()
        for island in world.islandsToSettle where island.isSettled {
            develop(island.islandID, in: &world, map: map)
        }
    }

    /// One step a turn: the port, then the huts, then the route with its home port.
    private func develop(_ island: IslandID, in world: inout World, map: [TileCoordinate: IslandID]) {
        guard let center = world.townCenter(onIsland: island, tileToIsland: map), center.state == .operational else { return }
        guard let port = world.playerBuildings(.port, on: island, map: map).first else {
            _ = PlayerBot.build(.port, from: center, in: &world) {
                PlayerBot.portSlot(on: island, nearest: home.anchor, in: $0)
            }
            return
        }
        if world.playerBuildings(.lumberjackHut, on: island, map: map).count < huts {
            _ = PlayerBot.build(.lumberjackHut, from: center, in: &world) { Self.hutSlot(near: center, in: $0) }
            return
        }
        guard port.state == .operational, world.homeRoute(from: port.id) == nil, let homeIsland = map[home.anchor]
        else { return }
        guard let homePort = world.playerBuildings(.port, on: homeIsland, map: map).first else {
            _ = PlayerBot.build(.port, from: home, in: &world) {
                PlayerBot.portSlot(on: homeIsland, nearest: home.anchor, in: $0)
            }
            return
        }
        if homePort.state == .operational {
            world.enqueue(.bringHome(port: port.id, good: .wood))
        }
    }

    /// A site with trees enough for full pace, or failing that with some.
    private static func hutSlot(near center: Building, in world: World) -> PlayerBot.Slot? {
        for forest in [fullPaceForest, RivalAI.hutMinForest] {
            if let slot = PlayerBot.slot(for: .lumberjackHut, within: 20, of: center.anchor, in: world, where: {
                world.forestTiles(inCatchmentOf: .lumberjackHut, at: $0) >= forest
            }) {
                return slot
            }
        }
        return nil
    }
}
