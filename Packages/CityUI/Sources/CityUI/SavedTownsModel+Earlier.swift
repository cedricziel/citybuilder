import CityCore
import Foundation

/// A town's earlier saves. Spec: `safe-town-saves` (`saved-towns`).
extension SavedTownsModel {
    struct EarlierPage: Equatable {
        let gameID: UUID
        let townName: String
        let needsUpdate: Bool
        /// Nil while the saves are read.
        var history: TownHistory?

        var rows: [TownSave] {
            history?.earlier ?? []
        }

        var isDamaged: Bool {
            false
        }
    }

    func canShowEarlier(_: Town) -> Bool {
        false
    }

    func offersEarlierLink(_: Town) -> Bool {
        false
    }

    func showEarlier(_: Town) {}

    func loadEarlier() async {}

    func choose(_: TownSave) {}

    func openChosen() async {}

    var copyName: String {
        ""
    }

    var confirmationMessage: String {
        ""
    }

    nonisolated static func rowTime(
        _: Date, now _: Date = Date(), in _: Language = .current, calendar _: Calendar = .current
    ) -> String {
        ""
    }
}
