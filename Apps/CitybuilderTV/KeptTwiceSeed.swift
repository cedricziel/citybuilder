#if DEBUG
import CityPersistence
import CityUI
import Foundation

/// `-uiTestKeptTwice`: a town changed both here and in the in-memory iCloud
/// since the last sync, so the launch sync keeps it twice. For the
/// walk-through test and shots of the banner that says so.
enum KeptTwiceSeed {
    static let flag = "-uiTestKeptTwice"

    static func run(store: SaveStore, sync: TVSaveSync, iCloud: InMemoryCloudKitClient) async {
        guard await iCloud.records.isEmpty else { return }
        let gameID = UUID()
        _ = try? store.save(UITestSeed.townWorld(), gameID: gameID)
        await sync.didSave(gameID: gameID)
        guard let synced = await iCloud.records[gameID] else { return }
        // Another Apple TV saves the town, and so does this one.
        _ = try? await iCloud.upload(
            gameID: gameID, body: synced.body, deviceID: "Another Apple TV", expecting: .anyRecord
        )
        _ = try? store.save(UITestSeed.livedTownWorld(), gameID: gameID)
    }
}
#endif
