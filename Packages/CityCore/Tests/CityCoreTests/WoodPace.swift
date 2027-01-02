@testable import CityCore

/// The lumberjack's and the forester's pace from the game data, so that
/// tests counting in their ticks follow a balance change.
enum WoodPace {
    static var hutBuild: Int {
        Int(BuildingCatalog.spec(for: .lumberjackHut).buildDurationTicks)
    }

    static var hutCycle: Int {
        Int(ProductionCatalog.recipe(for: .lumberjackHut)?.cycleTicks ?? 0)
    }

    static var planting: Int {
        Int(BuildingKind.forester.plantTicks ?? 0)
    }
}
