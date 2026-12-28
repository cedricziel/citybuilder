import CityCore

// Spec: `platform-shells` / A note warns of a hungry winter, A hungry house names winter.

extension GameSession {
    /// Nil unless autumn has just the town to warn: its most peopled island's food won't last
    /// the winter, and it hasn't yet shown that it gets through one at its size.
    func winterNote() -> SailingNote? {
        guard world.calendar.isActive, world.date.season == .autumn,
              Self.isWinterNews(after: world.statistics.seasons, residents: world.residents(atLeast: .peasants))
        else { return nil }
        let towns = world.islandPlaces.filter { $0.owner == .player }
        guard let town = towns.max(by: { $0.residents < $1.residents }), town.residents > 0 else { return nil }
        let forecast = world.winterFood(on: town.islandID)
        guard !forecast.lasts else { return nil }
        let text = switch forecast.farms {
        case 0: GameText.string("note.winter.text.none", forecast.residents)
        case 1: GameText.string("note.winter.text.one", forecast.feeds, forecast.residents)
        default: GameText.string("note.winter.text.many", forecast.farms, forecast.feeds, forecast.residents)
        }
        // With more than one island, "your farms" needs a place.
        let title = towns.count > 1
            ? GameText.string("note.winter.title.town", islandName(town.islandID))
            : GameText.string("note.winter.title")
        return SailingNote(kind: .winter(town.islandID), title: title, text: text)
    }

    /// True before the town's first winter, after one that people left in, and once more people
    /// live there than at the end of the last winter.
    static func isWinterNews(after seasons: [SeasonStatistics], residents now: Int) -> Bool {
        let residents = { (season: Int) in
            seasons.first { $0.season == season }?.residents.values.reduce(0, +) ?? 0
        }
        let lived = seasons.last {
            $0.season % Season.allCases.count == Season.winter.rawValue
                && max(residents($0.season), residents($0.season - 1)) > 0
        }
        guard let winter = lived?.season else { return true }
        return residents(winter) < residents(winter - 1) || now > residents(winter)
    }
}

extension World {
    /// Whether winter is what a hungry `house` of the player's suffers from, asked in one of
    /// `seasons`. `known` keeps each island's answer, so that a street of houses walks the town once.
    func blamesWinter(_ house: Building, known: inout [IslandID: Bool], seasons: [Season] = [.winter]) -> Bool {
        guard calendar.isActive, seasons.contains(date.season), house.owner == .player,
              let island = islandFor(building: house, tileToIsland: tileToIslandMap())
        else { return false }
        let answer = known[island] ?? winterFood(on: island).isWinterTheMainCause
        known[island] = answer
        return answer
    }

    func blamesWinter(_ house: Building, seasons: [Season] = [.winter]) -> Bool {
        var known: [IslandID: Bool] = [:]
        return blamesWinter(house, known: &known, seasons: seasons)
    }
}
