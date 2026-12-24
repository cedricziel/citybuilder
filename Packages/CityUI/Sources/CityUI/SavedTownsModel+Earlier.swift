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

        /// What can be opened, newest first. One state kept under two names is
        /// listed once, and the one the town is in now not at all.
        var rows: [TownSave] {
            guard let history else { return [] }
            var listed = Set([history.now?.writtenAt].compactMap(\.self))
            return history.earlier
                .sorted { ($1.writtenAt, $0.kind.rawValue) < ($0.writtenAt, $1.kind.rawValue) }
                .filter { listed.insert($0.writtenAt).inserted }
        }

        /// The town's own save doesn't open. A newer version's save is fine.
        var isDamaged: Bool {
            guard let history else { return false }
            return history.now == nil && !needsUpdate
        }
    }

    /// A damaged town is offered its saves only when one of them opens.
    func canShowEarlier(_ town: Town) -> Bool {
        switch town.reading {
        case .none: false
        case .unreadable: damagedWithSaves.contains(town.id)
        case .ready, .needsUpdate: true
        }
    }

    /// A damaged town says so on its row; any other has the menu.
    func offersEarlierLink(_ town: Town) -> Bool {
        guard case .unreadable = town.reading else { return false }
        return damagedWithSaves.contains(town.id)
    }

    func showEarlier(_ town: Town) {
        guard canShowEarlier(town) else { return }
        let needsUpdate = if case .needsUpdate = town.reading { true } else { false }
        earlierPage = EarlierPage(gameID: town.id, townName: title(of: town), needsUpdate: needsUpdate)
    }

    func loadEarlier() async {
        guard let gameID = earlierPage?.gameID else { return }
        let history = await readHistory(gameID)
        guard earlierPage?.gameID == gameID else { return }
        earlierPage?.history = history
    }

    func readHistory(_ gameID: UUID) async -> TownHistory {
        let saveStore = saveStore
        return await Task.detached(priority: .userInitiated) {
            saveStore.townHistory(gameID: gameID)
        }.value
    }

    func choose(_ save: TownSave) {
        chosenSave = save
        isConfirmingEarlier = true
    }

    /// What the town made from the chosen save will be called.
    var copyName: String {
        TownName.copy(of: earlierPage?.townName ?? "", taken: Set(towns.map { title(of: $0) }))
    }

    var confirmationMessage: String {
        guard let save = chosenSave, let page = earlierPage else { return "" }
        let isToday = Calendar.current.isDateInToday(save.writtenAt)
        return GameText.string(
            isToday ? "towns.earlier.confirmMessage" : "towns.earlier.confirmMessageDay",
            copyName, Self.moment(save.writtenAt), page.townName
        )
    }

    /// Makes the new town and goes back to the list, where it is on top.
    func openChosen() async {
        guard let save = chosenSave, let page = earlierPage else { return }
        let name = copyName
        let saveStore = saveStore
        let made = await Task.detached(priority: .userInitiated) {
            try? saveStore.openEarlierSave(save, of: page.gameID, named: name)
        }.value
        guard let made else {
            earlierFailed = true
            return
        }
        reload()
        earlierPage = nil
        focusedTown = made
        townsChanged()
    }

    /// The time alone today, "Yesterday, 21:15", else the day and the time.
    nonisolated static func rowTime(
        _ date: Date,
        now: Date = Date(),
        in language: Language = .current,
        calendar: Calendar = .current
    ) -> String {
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(date, inSameDayAs: yesterday) {
            return GameText.string("towns.earlier.yesterday", time(date, in: language, calendar: calendar), in: language)
        }
        return moment(date, now: now, in: language, calendar: calendar)
    }

    /// The time alone today, else the day too, as the player writes dates.
    nonisolated static func moment(
        _ date: Date,
        now: Date = Date(),
        in language: Language = .current,
        calendar: Calendar = .current
    ) -> String {
        guard !calendar.isDate(date, inSameDayAs: now) else { return time(date, in: language, calendar: calendar) }
        var style = Date.FormatStyle(locale: language.locale, calendar: calendar, timeZone: calendar.timeZone)
            .day()
            .month(.wide)
            .hour()
            .minute()
        if !calendar.isDate(date, equalTo: now, toGranularity: .year) {
            style = style.year()
        }
        return date.formatted(style)
    }

    private nonisolated static func time(_ date: Date, in language: Language, calendar: Calendar) -> String {
        var style = Date.FormatStyle(locale: language.locale, calendar: calendar, timeZone: calendar.timeZone)
        style = style.hour().minute()
        return date.formatted(style)
    }
}
