#if DEBUG
import CityPersistence
import CityUI
import Foundation

/// A town another device changed, in the in-memory iCloud: for the
/// walk-through tests and shots of the banner that says it is kept twice.
enum KeptTwiceSeed {
    /// Changed on both sides before the launch sync, which keeps it twice.
    static let flag = "-uiTestKeptTwice"
    /// Changed in iCloud after the launch sync, so that the game's next save
    /// finds it.
    static let inPlayFlag = "-uiTestKeptInPlay"

    /// The launch sync, with the conflict the flags ask for.
    static func launch(
        store: SaveStore, sync: TVSaveSync, iCloud: InMemoryCloudKitClient, arguments: [String]
    ) async -> TVLaunchSyncResult {
        // The title screen can come back, and syncs again.
        guard await iCloud.records.isEmpty else { return await sync.launch() }
        let inPlay = arguments.contains(inPlayFlag)
        let gameID = UUID()
        // The other device's town has to differ: the same save uploaded again
        // is no conflict.
        _ = try? store.save(UITestSeed.townWorld(houses: 2), gameID: gameID)
        let elsewhere = (try? Data(contentsOf: store.url(for: gameID))) ?? Data()
        _ = try? store.save(UITestSeed.townWorld(), gameID: gameID)
        await sync.didSave(gameID: gameID)
        if !inPlay {
            await savedElsewhere(gameID, elsewhere, iCloud: iCloud)
            _ = try? store.save(UITestSeed.livedTownWorld(), gameID: gameID)
        }
        let result = await sync.launch()
        if inPlay { await savedElsewhere(gameID, elsewhere, iCloud: iCloud) }
        return result
    }

    private static func savedElsewhere(_ gameID: UUID, _ body: Data, iCloud: InMemoryCloudKitClient) async {
        _ = try? await iCloud.upload(
            gameID: gameID, body: body, deviceID: "Another Apple TV", expecting: .anyRecord
        )
    }
}
#endif
