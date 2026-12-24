import CityCore
import SwiftUI

/// The big town Settings opens for a speed test, as the app shell provides it. Nothing played in it
/// is saved.
public struct TestTownSource: Sendable {
    let isOffered: @Sendable () async -> Bool
    let load: @Sendable () throws -> World

    public init(isOffered: @escaping @Sendable () async -> Bool, load: @escaping @Sendable () throws -> World) {
        self.isOffered = isOffered
        self.load = load
    }
}

extension EnvironmentValues {
    /// The title screen under its Settings sheet, which opens the test town. Nil during a game.
    @Entry var titleScreen: TitleScreenViewModel?
}
