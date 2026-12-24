import CityCore
import Foundation

/// What a Your Towns row shows of a loaded save.
struct TownDetails: Equatable, Sendable {
    let age: Age
    let year: Int
    let residents: Int
    /// Set for a chapter game.
    let chapterID: String?
}

extension TownDetails {
    init(world: World) {
        self.init(
            age: world.age,
            year: world.date.year,
            residents: Int(world.snapshot().totalPopulation),
            chapterID: world.chapterRules.chapterID
        )
    }
}

/// Your Towns: every save, newest first, filled in as each one loads.
/// Spec: `safe-town-saves` (release slice, A6).
@MainActor
@Observable
final class SavedTownsModel: Identifiable {
    enum RowState: Equatable {
        case loading
        case ready(TownDetails)
        case unreadable
    }

    struct Town: Identifiable, Equatable {
        let save: SaveSummary
        var state = RowState.loading

        var id: UUID {
            save.gameID
        }

        var canOpen: Bool {
            state != .unreadable
        }
    }

    private(set) var towns: [Town]
    /// A row's town that didn't open. The sheet shows it: the title's alert
    /// can't appear under a sheet.
    private(set) var openFailure: SaveLoadFailure?
    let progress: CampaignProgressModel
    private let saveStore: SaveStoreFacade
    private let openSave: (UUID) -> SaveLoadFailure?

    init(
        saves: [SaveSummary],
        saveStore: SaveStoreFacade,
        progress: CampaignProgressModel,
        open: @escaping (UUID) -> SaveLoadFailure?
    ) {
        towns = saves.sorted { $0.writeDate > $1.writeDate }.map { Town(save: $0) }
        self.saveStore = saveStore
        self.progress = progress
        openSave = open
    }

    /// Loads one save at a time off the main actor, until every row is filled
    /// or the task is cancelled, as it is when the sheet closes.
    func loadDetails() async {
        for index in towns.indices where towns[index].state == .loading {
            guard !Task.isCancelled else { return }
            let saveStore = saveStore, gameID = towns[index].id
            let details = await Task.detached(priority: .userInitiated) {
                (try? saveStore.load(gameID: gameID)).map { TownDetails(world: $0) }
            }.value
            towns[index].state = details.map(RowState.ready) ?? .unreadable
        }
    }

    func open(_ town: Town) {
        guard town.canOpen else { return }
        UISounds.play(.tap)
        openFailure = openSave(town.id)
    }

    func dismissOpenFailure() {
        openFailure = nil
    }

    /// "Medieval · 1206", or the chapter's title.
    func heading(of town: TownDetails) -> String {
        chapter(of: town)?.displayTitle ?? "\(town.age.displayName) · \(ChapterText.year(town.year))"
    }

    /// The residents, after the year for a chapter.
    func summaryLine(of town: TownDetails) -> String {
        let residents = GameText.string("count.resident", town.residents)
        return chapter(of: town) == nil ? residents : "\(ChapterText.year(town.year)) · \(residents)"
    }

    private func chapter(of town: TownDetails) -> Chapter? {
        town.chapterID.flatMap { progress.chapter($0) }
    }

    /// "Played 2 hours ago" within a week, else "Played December 18".
    nonisolated static func playedText(
        _ date: Date,
        now: Date = Date(),
        in language: Language = .current,
        calendar: Calendar = .current
    ) -> String {
        let date = min(date, now)
        let when: String
        if now.timeIntervalSince(date) < 7 * 86400 {
            let relative = RelativeDateTimeFormatter()
            relative.locale = language.locale
            relative.calendar = calendar
            relative.dateTimeStyle = .named
            when = relative.localizedString(for: date, relativeTo: now)
        } else {
            var style = Date.FormatStyle(locale: language.locale, calendar: calendar, timeZone: calendar.timeZone)
                .day()
                .month(.wide)
            if !calendar.isDate(date, equalTo: now, toGranularity: .year) {
                style = style.year()
            }
            when = date.formatted(style)
        }
        return GameText.string("title.played", when, in: language)
    }

    /// The building drawn beside a town of that age. An age a data pack adds
    /// has none picked here and shows its signature project.
    nonisolated static func picture(for age: Age) -> BuildingKind {
        pictures[age] ?? age.signature
    }

    private nonisolated static let pictures: [Age: BuildingKind] = [
        .antiquity: .vineyard, .medieval: .house, .renaissance: .guildHall, .industrial: .smelter, .modern: .monument
    ]
}
