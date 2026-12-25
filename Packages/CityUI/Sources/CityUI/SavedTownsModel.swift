import CityCore
import Foundation

/// Your Towns: every save, newest first, filled in as each one is read.
/// Spec: `safe-town-saves` (release slice, A6; `saved-towns`).
@MainActor
@Observable
final class SavedTownsModel: Identifiable {
    struct Town: Identifiable, Equatable {
        let save: SaveSummary
        /// Nil while the save is being read.
        var reading: TownReading?

        var id: UUID {
            save.gameID
        }

        var canOpen: Bool {
            switch reading {
            case .none, .ready: true
            case .needsUpdate, .unreadable: false
            }
        }

        var details: TownDetails? {
            reading?.details
        }
    }

    enum SectionID {
        case freePlay, campaigns
    }

    struct Section: Identifiable, Equatable {
        let id: SectionID
        let title: String
        let towns: [Town]
    }

    private(set) var towns: [Town]
    /// A row's town that didn't open. The sheet shows it: the title's alert
    /// can't appear under a sheet.
    private(set) var openFailure: SaveLoadFailure?
    /// The rename dialog is up.
    var isRenaming = false
    var renameFailed = false
    /// What the rename field holds.
    var draft = "" {
        didSet {
            let limited = TownName.limited(draft)
            if draft != limited { draft = limited }
        }
    }

    /// The name an emptied field brings back.
    private(set) var originalName = ""
    /// The town being renamed, and the field as the dialog opened.
    private var renameTarget: (id: UUID, draft: String)?
    /// The delete confirmation is up.
    var isConfirmingDelete = false
    var deleteFailed = false
    /// The town as its row named it when Delete was chosen.
    private(set) var deleteName = ""
    /// The row VoiceOver goes to after a deletion.
    var focusedTown: UUID?
    private var deleteTarget: UUID?
    /// The page of one town's earlier saves, while it is shown.
    var earlierPage: EarlierPage?
    /// The save the confirmation asks about.
    var chosenSave: TownSave?
    var isConfirmingEarlier = false
    var earlierFailed = false
    /// Damaged towns that have a save which opens.
    var damagedWithSaves: Set<UUID> = []
    /// The names of towns with nothing stored about them that don't open.
    private var lostNames: [UUID: String] = [:]
    let progress: CampaignProgressModel
    let saveStore: SaveStoreFacade
    private let openSave: (UUID) -> SaveLoadFailure?
    private let renamed: () -> Void
    /// A town was deleted or added: the title looks again.
    let townsChanged: () -> Void

    init(
        saves: [SaveSummary],
        saveStore: SaveStoreFacade,
        progress: CampaignProgressModel,
        renamed: @escaping () -> Void = {},
        townsChanged: @escaping () -> Void = {},
        open: @escaping (UUID) -> SaveLoadFailure?
    ) {
        towns = saves.sorted { $0.writeDate > $1.writeDate }.map { save in
            Town(save: save, reading: saveStore.cachedDetails(gameID: save.gameID).map(TownReading.ready))
        }
        self.saveStore = saveStore
        self.progress = progress
        openSave = open
        self.renamed = renamed
        self.townsChanged = townsChanged
    }

    /// Reads one save at a time off the main actor, until every row is filled
    /// or the task is cancelled, as it is when the sheet closes.
    func loadDetails() async {
        // By ID: a row can be deleted while another is read.
        for gameID in towns.filter({ $0.reading == nil }).map(\.id) {
            guard !Task.isCancelled else { return }
            let saveStore = saveStore
            let (reading, lostName) = await Task.detached(priority: .userInitiated) {
                let reading = saveStore.readTown(gameID: gameID)
                return (reading, reading.details == nil ? saveStore.defaultName(gameID: gameID) : nil)
            }.value
            guard let index = towns.firstIndex(where: { $0.id == gameID }) else { continue }
            lostNames[gameID] = lostName
            towns[index].reading = reading
            if case .unreadable = reading, await !readHistory(gameID).earlier.isEmpty {
                damagedWithSaves.insert(gameID)
            }
        }
    }

    /// Lists the saves again, keeping what has been read about each.
    func reload() {
        let read = Dictionary(towns.map { ($0.id, $0.reading) }) { first, _ in first }
        let saves = (try? saveStore.listSaves()) ?? []
        towns = saves.sorted { $0.writeDate > $1.writeDate }.map { save in
            Town(
                save: save,
                reading: read[save.gameID] ?? saveStore.cachedDetails(gameID: save.gameID).map(TownReading.ready)
            )
        }
    }

    /// Free play first, then campaigns and scenarios; a town not read yet
    /// counts as free play. Empty sections are left out.
    var sections: [Section] {
        let isCampaign = { (town: Town) in (town.details?.origin ?? .freePlay) != .freePlay }
        return [
            Section(id: .freePlay, title: GameText.string("towns.freePlay"), towns: towns.filter { !isCampaign($0) }),
            Section(id: .campaigns, title: GameText.string("towns.campaigns"), towns: towns.filter(isCampaign))
        ].filter { !$0.towns.isEmpty }
    }

    func open(_ town: Town) {
        guard town.canOpen else { return }
        UISounds.play(.tap)
        openFailure = openSave(town.id)
    }

    func dismissOpenFailure() {
        openFailure = nil
    }

    /// The town's name, or the save's date until it has been read.
    func title(of town: Town) -> String {
        TownTitles.titles(knownDetails, progress: progress)[town.id] ?? lostNames[town.id] ?? town.save.displayName
    }

    private var knownDetails: [UUID: TownDetails] {
        Dictionary(towns.compactMap { town in town.details.map { (town.id, $0) } }) { first, _ in first }
    }

    /// Renaming writes the town's details, so there have to be some. That
    /// holds for a town that can't be opened, too.
    func canRename(_ town: Town) -> Bool {
        town.details != nil
    }

    /// Any town that has been read, whether or not it can be opened. Not
    /// before: its row still shows a date instead of its name.
    func canDelete(_ town: Town) -> Bool {
        town.reading != nil
    }

    func startDelete(_ town: Town) {
        guard canDelete(town) else { return }
        deleteName = title(of: town)
        deleteTarget = town.id
        isConfirmingDelete = true
    }

    /// A town that could not be deleted stays listed, as it was read, so its
    /// row keeps its name.
    func commitDelete() {
        guard let gameID = deleteTarget else { return }
        deleteTarget = nil
        do {
            try saveStore.deleteTown(gameID: gameID)
        } catch {
            deleteFailed = true
            return
        }
        let row = sections.flatMap(\.towns).firstIndex { $0.id == gameID } ?? 0
        towns.removeAll { $0.id == gameID }
        let rows = sections.flatMap(\.towns)
        focusedTown = rows.isEmpty ? nil : rows[min(row, rows.count - 1)].id
        if openFailure?.gameID == gameID { openFailure = nil }
        townsChanged()
    }

    func startRename(_ town: Town) {
        guard canRename(town) else { return }
        var unnamed = knownDetails
        unnamed[town.id]?.name = nil
        originalName = TownTitles.titles(unnamed, progress: progress)[town.id] ?? ""
        draft = title(of: town)
        renameTarget = (town.id, draft)
        isRenaming = true
    }

    /// An untouched field changes nothing. The original name, typed or left by
    /// an empty field, isn't stored: the town keeps following its title.
    func commitRename() {
        guard let target = renameTarget, let index = towns.firstIndex(where: { $0.id == target.id }) else { return }
        renameTarget = nil
        guard draft != target.draft else { return }
        let cleaned = TownName.cleaned(draft)
        let name = cleaned == originalName ? nil : cleaned
        do {
            try saveStore.renameTown(gameID: target.id, to: name)
        } catch {
            renameFailed = true
            return
        }
        towns[index].reading = towns[index].reading?.named(name)
        renamed()
    }

    /// "The Long Chronicle · Chapter 3" or "Scenario".
    func subtitle(of town: Town) -> String? {
        switch town.details?.origin {
        case .scenario: return GameText.string("towns.scenario")
        case let .chapter(id):
            for campaign in progress.campaigns {
                guard let index = campaign.chapters.firstIndex(of: id) else { continue }
                return "\(campaign.displayTitle) · \(GameText.string("chapter.number", index + 1))"
            }
            return nil
        case .freePlay, nil: return nil
        }
    }

    /// "Medieval · 1206 · 184 residents"; a campaign or scenario town leaves
    /// out the age and, while it runs, adds its goals.
    func detailLine(of town: Town) -> String? {
        guard let details = town.details else { return nil }
        let isCampaign = details.origin != .freePlay
        var parts = isCampaign ? [] : [details.age.displayName]
        parts += [ChapterText.year(details.year), GameText.string("count.resident", details.residents)]
        if isCampaign, details.outcome == .running, details.goalsTotal > 0 {
            parts.append(GameText.string("towns.goals", details.goalsMet, details.goalsTotal))
        }
        return parts.joined(separator: " · ")
    }

    /// Won or lost, for a campaign or scenario town.
    func result(of town: Town) -> TownDetails.Outcome? {
        guard let details = town.details, details.origin != .freePlay, details.outcome != .running else { return nil }
        return details.outcome
    }

    /// Why a row is disabled.
    static func warning(for town: Town) -> String? {
        switch town.reading {
        case .needsUpdate: GameText.string("title.townNeedsUpdate")
        case .unreadable: GameText.string("title.townUnreadable")
        case .none, .ready: nil
        }
    }

    /// `line` wrapping only between its items, after a separator.
    nonisolated static func unbroken(_ line: String) -> String {
        line.components(separatedBy: " · ")
            .map { $0.replacingOccurrences(of: " ", with: "\u{A0}") }
            .joined(separator: "\u{A0}· ")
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
