import CityCore

/// What a lumberjack's and a forester's cards say about the wood. Spec:
/// `platform-shells` / Forestry in the inspector and while placing.
extension InspectorViewModel {
    static func woodLines(for building: Building, in snapshot: WorldSnapshot) -> [String] {
        guard let count = snapshot.catchments[building.id] else { return [] }
        if let outlook = snapshot.woodOutlooks[building.id] {
            return [outlookLine(outlook, trees: count)].compactMap(\.self)
        }
        // Without open grass the card's problem says it, and nothing is planted.
        guard building.kind == .forester, count > 0 else { return [] }
        return [plantingLine(winter: snapshot.calendar.isActive)]
    }

    /// Nil where the card's problem line already says it.
    static func outlookLine(_ outlook: WoodOutlook, trees: Int) -> String? {
        switch outlook {
        case .forester: GameText.string(trees == 0 ? "wood.waits" : "wood.forester")
        case .regrows: GameText.string("wood.regrows")
        case .foresterWithoutRoom: trees == 0 ? nil : GameText.string("wood.noRoom", fellingTime(of: trees))
        case .runsOut: trees == 0 ? nil : GameText.string("wood.runsOut", fellingTime(of: trees))
        }
    }

    static func plantingLine(winter: Bool) -> String {
        let seconds = Int(BuildingKind.forester.plantTicks ?? 0) / 10
        // A forester plants at half pace in winter, as farms grow.
        return winter
            ? GameText.string("forester.plants.winter", seconds, seconds * 2)
            : GameText.string("forester.plants", seconds)
    }

    /// How long one lumberjack takes to fell `trees` trees.
    private static func fellingTime(of trees: Int) -> String {
        let cycle = ProductionCatalog.recipe(for: .lumberjackHut)?.cycleTicks ?? 0
        return clock(ticks: UInt32(UInt64(trees) * cycle))
    }
}
