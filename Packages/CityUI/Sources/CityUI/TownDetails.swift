import CityCore
import Foundation

/// What is known of a saved town without opening it.
public struct TownDetails: Equatable, Sendable {
    public enum Origin: Hashable, Sendable {
        case freePlay
        case scenario(Scenario)
        case chapter(String)
    }

    public enum Outcome: Sendable {
        case running, won, lost
    }

    /// The player's own name, nil until the town is renamed.
    public var name: String?
    /// Shown for a free-play town without a name of its own.
    public var defaultName: String
    public var origin: Origin
    public var created: Date
    public var age: Age
    public var year: Int
    public var residents: Int
    public var outcome: Outcome
    public var goalsMet: Int
    public var goalsTotal: Int

    public init(
        name: String? = nil, defaultName: String = "", origin: Origin = .freePlay, created: Date = .distantPast,
        age: Age, year: Int, residents: Int, outcome: Outcome = .running, goalsMet: Int = 0, goalsTotal: Int = 0
    ) {
        self.name = name
        self.defaultName = defaultName
        self.origin = origin
        self.created = created
        self.age = age
        self.year = year
        self.residents = residents
        self.outcome = outcome
        self.goalsMet = goalsMet
        self.goalsTotal = goalsTotal
    }

    /// Goes by its scenario's or chapter's title, numbered among its like.
    var isNumbered: Bool {
        name == nil && origin != .freePlay
    }

    /// For a store that keeps no details.
    init(world: World) {
        self.init(
            origin: world.chapterRules.chapterID.map(Origin.chapter) ?? .freePlay,
            age: world.age,
            year: world.date.year,
            residents: world.playerPopulation,
            outcome: world.scenarioWon ? .won : world.isLost ? .lost : .running
        )
    }
}

/// How reading a town's details went.
public enum TownReading: Equatable, Sendable {
    case ready(TownDetails)
    /// A newer version of the game saved it; what was stored about it still shows.
    case needsUpdate(TownDetails?)
    case unreadable(TownDetails?)

    var details: TownDetails? {
        switch self {
        case let .ready(details): details
        case let .needsUpdate(details), let .unreadable(details): details
        }
    }

    func named(_ name: String?) -> TownReading {
        var details = details
        details?.name = name
        switch self {
        case .ready: return details.map(TownReading.ready) ?? self
        case .needsUpdate: return .needsUpdate(details)
        case .unreadable: return .unreadable(details)
        }
    }
}

/// What a player may call a town. Spec: `saved-towns` / A town can be renamed.
enum TownName {
    static let limit = 24

    /// `draft` as far as the field takes it: the limit in characters as the
    /// player sees them, not counting leading spaces, which are trimmed.
    static func limited(_ draft: String) -> String {
        String(draft.prefix(draft.prefix(while: \.isWhitespace).count + limit))
    }

    /// What a town made from an earlier save is called: "Saltmere (earlier)",
    /// then "(earlier 2)". The name gives way, a whole character at a time, so
    /// that the suffix fits.
    static func copy(of name: String, taken: Set<String>, in language: Language = .current) -> String {
        let suffixed = { (name: String, number: Int) in
            number == 1
                ? GameText.string("towns.earlier.copyName", name, in: language)
                : GameText.string("towns.earlier.copyNameNumbered", name, number, in: language)
        }
        // A copy of a copy doesn't say so twice.
        let old = (1 ... 99).map { suffixed("", $0) }.first { name.hasSuffix($0) }
        let original = old.map { String(name.dropLast($0.count)) } ?? name
        var number = 1
        while true {
            let room = limit - suffixed("", number).count
            let copy = suffixed(String(original.prefix(room)).trimmingCharacters(in: .whitespaces), number)
            if !taken.contains(copy) { return copy }
            number += 1
        }
    }

    /// The name as it is kept: without spaces at the ends and no longer than
    /// the limit. Nil when nothing is left, which means the original name.
    static func cleaned(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let limited = String(trimmed.prefix(limit)).trimmingCharacters(in: .whitespaces)
        return limited.isEmpty ? nil : limited
    }
}

/// The names towns go by on screen. Spec: `saved-towns` / Towns have names.
@MainActor
enum TownTitles {
    /// The player's name, else the scenario's or chapter's title, else the
    /// default name. Towns that share a title are numbered oldest first.
    static func titles(_ towns: [UUID: TownDetails], progress: CampaignProgressModel) -> [UUID: String] {
        var titles: [UUID: String] = [:]
        var shared: [TownDetails.Origin: [(id: UUID, created: Date)]] = [:]
        for (id, town) in towns {
            if let name = town.name {
                titles[id] = name
            } else if let title = originTitle(town.origin, progress: progress) {
                titles[id] = title
                shared[town.origin, default: []].append((id, town.created))
            } else if !town.defaultName.isEmpty {
                titles[id] = town.defaultName
            } else {
                titles[id] = "\(town.age.displayName) · \(ChapterText.year(town.year))"
            }
        }
        for group in shared.values {
            let oldestFirst = group.sorted { ($0.created, $0.id.uuidString) < ($1.created, $1.id.uuidString) }
            for (index, town) in oldestFirst.enumerated().dropFirst() {
                titles[town.id]? += " \(index + 1)"
            }
        }
        return titles
    }

    private static func originTitle(_ origin: TownDetails.Origin, progress: CampaignProgressModel) -> String? {
        switch origin {
        case .freePlay: nil
        case let .scenario(scenario): GameText.string(scenario.titleKey)
        case let .chapter(id): progress.chapter(id)?.displayTitle
        }
    }
}
