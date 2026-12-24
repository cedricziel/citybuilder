import CityPersistence
import Foundation
import Testing
@testable import CityCore
@testable import CityShell
@testable import CityUI

/// Writes the town `TestTown` bundles: `make test-town`, after a change to the save format or to
/// what a big town looks like. Skipped in a normal test run.
///
/// The player is a plain script on the rivals' town plan, with money and materials handed to them,
/// so the town is big rather than well run.
@MainActor
@Suite("Test town generator")
struct TestTownGenerator {
    private static let wanted = 110
    /// Year 5 begins after four whole years.
    private static let ticks = 4 * Int(CalendarState.ticksPerYear)
    /// Ticks between building turns.
    private static let turn = 20
    /// Buildings a turn adds: houses for the most part, fed and supplied.
    private static let order: [BuildingKind] = [
        .house, .house, .farm, .house, .lumberjackHut, .house, .sawmill, .house, .forester, .house
    ]

    @Test("write the bundled test town", .enabled(if: ProcessInfo.processInfo.environment["WRITE_TEST_TOWN"] != nil))
    func write() throws {
        let world = try town()
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("test-town-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = SaveStore(baseDirectory: folder)
        // A fixed ID and date, so the same code writes the same file.
        let id = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000001"))
        try store.save(world, gameID: id, at: Date(timeIntervalSinceReferenceDate: 0))
        let save = try Data(contentsOf: store.url(for: id))
        let compressed = try (save as NSData).compressed(using: .lzma) as Data
        let target = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("../../Sources/CityShell/Resources/\(TestTown.fileName)")
            .standardized
        try compressed.write(to: target)
        let built = world.buildings.values.filter { $0.owner == .player && $0.kind != .road }.count
        print("test town: \(built) player buildings, \(save.count) bytes, \(compressed.count) compressed")
    }

    private func town() throws -> World {
        let dialog = NewGameDialogViewModel(layout: .archipelago)
        // Fires and blights would make one measurement unlike the next.
        dialog.seasonalEvents = false
        var world = try #require(dialog.commit())
        let center = try #require(
            world.buildings.values
                .filter { $0.kind == .townCenter && $0.owner == .player }
                .min { $0.id.raw < $1.id.raw }
        ).anchor
        var next = 0
        for tick in 0 ..< Self.ticks {
            if tick.isMultiple(of: Self.turn) {
                world.economy.balance = max(world.economy.balance, 20000)
                world.testMaterialCredits = [.wood: 1000, .planks: 1000]
                if place(Self.order[next % Self.order.count], in: &world, around: center) { next += 1 }
            }
            _ = world.tick()
        }
        // From here the town lives on its own stores, as any town does.
        world.testMaterialCredits = [:]
        return world
    }

    /// Enqueues `kind` with its roads, or a marketplace when houses need one first. False when no
    /// slot is free or enough stands already.
    private func place(_ kind: BuildingKind, in world: inout World, around center: TileCoordinate) -> Bool {
        let built = world.buildings.values.filter { $0.owner == .player && $0.kind != .road }.count
        guard built < Self.wanted else { return false }
        var plan = RivalTownPlan(world: world, owner: .player, center: center)
        let wanted = kind == .house && plan.needsMarketplace() ? .marketplace : kind
        guard let slot = plan.slot(for: wanted) else {
            // No slot for this kind: go on to the next.
            return true
        }
        for command in slot.roads.map({ Command.place(.road, at: $0) }) + [.place(wanted, at: slot.anchor)] {
            world.enqueue(command)
        }
        return wanted == kind
    }
}
