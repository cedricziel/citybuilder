import Foundation

/// The way to the luxury's crop in four steps. Spec: `platform-shells` /
/// Sailing steps.
public struct SailingSteps: Equatable, Sendable {
    /// In the order the card lists them.
    public enum Step: CaseIterable, Hashable, Sendable {
        /// An operational port on `islandID`.
        case port
        /// Enough operational gardens on `islandID`.
        case gardens
        /// An operational port and the luxury's workshop on the home island.
        case homePortAndWorkshop
        /// A ship sails for the luxury or its crop, or has landed it at home.
        case bringHome
    }

    /// Gardens the second step asks for.
    public static let gardenCount = 2

    public let chain: LuxuryChain
    /// The island the steps lead to, the same as the wish's.
    public let islandID: IslandID
    public let homeIslandID: IslandID
    public let met: Set<Step>
}

public extension World {
    /// The steps as the world stands; nil when it is not an island game or no
    /// island of the player's grows the crop. Looks at every building, so ask
    /// once a tick at most, and only while the steps show.
    var sailingSteps: SailingSteps? {
        let map = tileToIslandMap()
        guard let target = luxuryIslandID, let home = homeIslandID(in: map) else { return nil }
        let chain = culture.luxuryChain
        var there: [BuildingKind: Int] = [:], atHome: [BuildingKind: Int] = [:]
        for building in buildings.values where building.owner == .player && building.state == .operational {
            let island = islandFor(building: building, tileToIsland: map)
            if island == target { there[building.kind, default: 0] += 1 }
            if island == home { atHome[building.kind, default: 0] += 1 }
        }
        var met: Set<SailingSteps.Step> = []
        if there[.port] != nil { met.insert(.port) }
        if there[chain.garden, default: 0] >= SailingSteps.gardenCount { met.insert(.gardens) }
        if atHome[.port] != nil, atHome[chain.producer] != nil { met.insert(.homePortAndWorkshop) }
        if islandGame?.luxuryFrom != nil || shipsLuxuryHome { met.insert(.bringHome) }
        return SailingSteps(chain: chain, islandID: target, homeIslandID: home, met: met)
    }
}
