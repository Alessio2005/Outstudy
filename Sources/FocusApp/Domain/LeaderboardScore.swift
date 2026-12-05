import Foundation

/// Het ENIGE dat FocusBlok voor het vriendenleaderboard van het toestel mag sturen.
///
/// Waarom zo beperkt (zie docs/app-store-compliance.md, eis C-4):
/// - Het Apple Developer Program License Agreement verbiedt het delen van apparaat- of gebruiksgegevens die
///   via het Family Controls-framework binnenkomen buiten de eigen schermtijdfunctie. Het aantal pogingen om
///   een geblokkeerde app te openen komt uit de ShieldAction-extensie (Family Controls) en gaat dus NIET mee.
///   Daarom ook geen XP: XP bevat een bonus die afhangt van die pogingen (Rewards.cleanBonusPercent).
/// - Dataminimalisatie (AVG art. 5 lid 1c, richtlijn 5.1.1(iii)): geen taak, vak, blokkeerlijst, tijdstippen
///   of losse blokken, alleen weektotalen.
///
/// Wie hier een veld toevoegt, moet ook de privacyverklaring, App Privacy-labels en LeaderboardScoreTests
/// bijwerken. De test controleert dat de JSON precies deze sleutels heeft.
struct LeaderboardScore: Codable, Equatable {
    /// Maandag van de week (ISO 8601), als "yyyy-MM-dd". Geen tijdstip, zodat er geen dagritme uit af te leiden is.
    var week: String
    /// Gefocuste minuten van afgeronde blokken in die week, gemeten met FocusBlok's eigen timer.
    var focusMinutes: Int
    /// Aantal afgeronde blokken in die week.
    var completedBlocks: Int

    enum CodingKeys: String, CodingKey {
        case week
        case focusMinutes = "focus_minutes"
        case completedBlocks = "completed_blocks"
    }

    /// Bovengrens als simpele controle tegen onzinwaarden; de server moet dit ook zelf controleren.
    static let maxMinutesPerWeek = 7 * 24 * 60

    static var isoWeekCalendar: Calendar {
        var cal = Calendar(identifier: .iso8601)
        cal.timeZone = .current
        return cal
    }

    /// Bouwt de score voor de week waarin `date` valt, uitsluitend uit eigen timergegevens van afgeronde blokken.
    static func make(from sessions: [StudySession], weekOf date: Date = Date(),
                     calendar: Calendar = isoWeekCalendar) -> LeaderboardScore {
        let start = calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? calendar.startOfDay(for: date)
        let inWeek = sessions.filter { session in
            session.completed && calendar.isDate(session.startedAt, equalTo: start, toGranularity: .weekOfYear)
        }
        let minutes = inWeek.reduce(0) { $0 + max(0, $1.focusedMinutes) }
        return LeaderboardScore(
            week: weekString(start, calendar: calendar),
            focusMinutes: min(minutes, maxMinutesPerWeek),
            completedBlocks: inWeek.count
        )
    }

    static func weekString(_ date: Date, calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}
