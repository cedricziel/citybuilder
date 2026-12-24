import Foundation

extension GameSession {
    /// The card for a town read from its backup, naming when that was made.
    /// `hourCycle` is the player's 12 or 24 hour clock.
    nonisolated static func backupCard(
        writtenAt: Date?,
        now: Date = Date(),
        calendar: Calendar = .current,
        in language: Language = .current,
        hourCycle: Locale.HourCycle = Locale.current.hourCycle
    ) -> SessionBanner {
        let title = GameText.string("banner.backup.title", in: language)
        guard let writtenAt else {
            return SessionBanner(title: title, description: GameText.string("banner.backup.text", in: language))
        }
        var clock = Locale.Components(locale: language.locale)
        clock.hourCycle = hourCycle
        let style = Date.FormatStyle(locale: Locale(components: clock), calendar: calendar, timeZone: calendar.timeZone)
        let time = writtenAt.formatted(style.hour().minute())
        let yesterday = calendar.date(byAdding: .day, value: -1, to: now)
        let description = if calendar.isDate(writtenAt, inSameDayAs: now) {
            GameText.string("banner.backup.today", time, in: language)
        } else if yesterday.map({ calendar.isDate(writtenAt, inSameDayAs: $0) }) == true {
            GameText.string("banner.backup.yesterday", time, in: language)
        } else {
            GameText.string("banner.backup.dated", writtenAt.formatted(style.day().month(.abbreviated).year()), in: language)
        }
        return SessionBanner(title: title, description: description)
    }
}
