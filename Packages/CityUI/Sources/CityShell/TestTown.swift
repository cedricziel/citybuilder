import CityCore
import CityPersistence
import Foundation
import StoreKit

/// The big archipelago town bundled for speed tests, offered in Debug and TestFlight builds only.
/// `make test-town` writes it. Spec: `platform-shells` / Test town.
enum TestTown {
    static let fileName = "TestTown.json.lzma"

    static var file: URL? {
        Bundle.module.url(forResource: fileName, withExtension: nil)
    }

    /// The town, read the way any save is, so an older one is migrated.
    static func load(decodingWith store: SaveStore) throws -> World {
        guard let file else { throw CocoaError(.fileNoSuchFile) }
        let save = try (Data(contentsOf: file) as NSData).decompressed(using: .lzma)
        return try store.decode(save as Data)
    }

    static func isOffered() async -> Bool {
        #if DEBUG
        return true
        #else
        // Offline, the App Store may not answer; the button then stays away.
        guard case let .verified(app) = try? await AppTransaction.shared else { return isTestBuild(nil) }
        return isTestBuild(app.environment)
        #endif
    }

    /// TestFlight builds run against the App Store's sandbox.
    static func isTestBuild(_ environment: AppStore.Environment?) -> Bool {
        environment == .sandbox
    }
}
