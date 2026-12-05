import Foundation

/// Het ENIGE dat FocusBlok voor het vriendenleaderboard van het toestel mag sturen: de body van `PUT /v1/me/stats`
/// (API-contract v1, /mnt/project-files/backend/api-contract-v1.md).
///
/// Waarom zo beperkt (zie docs/app-store-compliance.md, eis C-1):
/// - Het Apple Developer Program License Agreement verbiedt het delen van apparaat- of gebruiksgegevens die
///   via het Family Controls-framework binnenkomen buiten de eigen schermtijdfunctie. Het aantal pogingen om
///   een geblokkeerde app te openen komt uit de ShieldAction-extensie (Family Controls) en gaat dus NIET mee.
/// - Daarom is `xp` hier NIET de XP uit het profiel: die bevat een bonus van 20% voor blokken zonder pogingen
///   (Rewards.cleanBonusPercent). Voor het leaderboard telt alleen 1 XP per gefocuste minuut van afgeronde blokken.
/// - Dataminimalisatie (AVG art. 5 lid 1c, richtlijn 5.1.1(iii)): geen taak, vak, blokkeerlijst, tijdstippen of
///   losse blokken, alleen minuten per dag, totalen en de streak.
///
/// Wie hier een veld toevoegt, moet ook de privacyverklaring, App Privacy-labels en LeaderboardStatsTests bijwerken.
/// De test controleert dat de JSON precies deze sleutels heeft.
struct LeaderboardStats: Codable, Equatable {
    struct Day: Codable, Equatable {
        /// "yyyy-MM-dd" in `timeZone`.
        var date: String
        /// Gefocuste minuten van afgeronde blokken die op deze dag begonnen, 0...1440.
        var focusMinutes: Int
    }

    var timeZone: String
    /// Maximaal `maxDays` dagen, nieuwste eerst, alleen dagen met minuten.
    var days: [Day]
    /// Alle gefocuste minuten van afgeronde blokken ooit (≥ som van `days`).
    var totalFocusMinutes: Int
    /// 1 XP per gefocuste minuut van afgeronde blokken, ZONDER de bonus die afhangt van Schermtijd-pogingen.
    var xp: Int
    /// Streak zoals de app die vandaag toont (gebaseerd op gefocuste minuten per dag, niet op pogingen).
    var streak: Int

    static let maxDays = 62
    static let maxMinutesPerDay = 1440
    static let maxXP = 10_000_000
    static let maxStreak = 10_000

    /// Bouwt de upload uitsluitend uit FocusBlok's eigen timergegevens van afgeronde blokken.
    static func make(from sessions: [StudySession], streak: Int, now: Date = Date(),
                     timeZone: TimeZone = .current) -> LeaderboardStats {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let completed = sessions.filter { $0.completed && $0.focusedMinutes > 0 }
        let total = completed.reduce(0) { $0 + $1.focusedMinutes }

        let today = cal.startOfDay(for: now)
        let oldest = cal.date(byAdding: .day, value: -(maxDays - 1), to: today) ?? today
        var perDay: [Date: Int] = [:]
        for s in completed {
            let day = cal.startOfDay(for: s.startedAt)
            guard day >= oldest, day <= today else { continue }
            perDay[day, default: 0] += s.focusedMinutes
        }
        let days = perDay.keys.sorted(by: >).map { day in
            Day(date: dateString(day, calendar: cal), focusMinutes: min(perDay[day] ?? 0, maxMinutesPerDay))
        }
        let cappedTotal = max(total, days.reduce(0) { $0 + $1.focusMinutes })
        return LeaderboardStats(
            timeZone: timeZone.identifier,
            days: days,
            totalFocusMinutes: cappedTotal,
            xp: min(total, maxXP),
            streak: min(max(streak, 0), maxStreak)
        )
    }

    static func dateString(_ date: Date, calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}
